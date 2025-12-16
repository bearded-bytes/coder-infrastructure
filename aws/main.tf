# =============================================================================
# AWS Backend Module - Main Implementation
# =============================================================================
# This module provisions AWS EC2 workspaces for Coder.
# Mappings are passed in from the calling template.
# =============================================================================

terraform {
  required_providers {
    coder = {
      source = "coder/coder"
    }
    aws = {
      source = "hashicorp/aws"
    }
    cloudinit = {
      source = "hashicorp/cloudinit"
    }
  }
}

# =============================================================================
# Providers
# =============================================================================

provider "aws" {
  region = local.aws_region
}

provider "coder" {}

# =============================================================================
# Coder Data Sources
# =============================================================================

data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

# =============================================================================
# Coder Parameters (Generated from Mappings)
# =============================================================================

data "coder_parameter" "region" {
  name         = "region"
  display_name = "Region"
  description  = "The region to deploy the workspace in"
  default      = var.default_region
  icon         = "/emojis/1f30e.png"
  mutable      = false
  order        = 1

  dynamic "option" {
    for_each = var.region_mappings
    content {
      name        = option.value.display
      description = option.value.description
      value       = option.key
    }
  }
}

data "coder_parameter" "size" {
  name         = "size"
  display_name = "Workspace Size"
  description  = "The size of your workspace"
  default      = var.default_size
  icon         = "/icon/memory.svg"
  mutable      = true
  order        = 2

  dynamic "option" {
    for_each = var.size_mappings
    content {
      name        = option.value.display
      description = option.value.description
      value       = option.key
    }
  }
}

data "coder_parameter" "disk_size" {
  name         = "disk_size"
  display_name = "Disk Size (GB)"
  description  = "Size of the persistent disk"
  default      = tostring(var.disk_config.default)
  icon         = "/emojis/1f4be.png"
  mutable      = false
  type         = "number"
  order        = 3

  validation {
    min = var.disk_config.min
    max = var.disk_config.max
  }
}

# =============================================================================
# Final Resolution (Parameters override env_config for interactive use)
# =============================================================================

locals {
  final_region    = coalesce(try(data.coder_parameter.region.value, null), local.selected_region)
  final_size      = coalesce(try(data.coder_parameter.size.value, null), local.selected_size)
  final_disk_size = coalesce(try(tonumber(data.coder_parameter.disk_size.value), null), local.disk_size)

  final_region_config = var.region_mappings[local.final_region]
  final_size_config   = var.size_mappings[local.final_size]
  final_aws_region    = local.final_region_config.value
  final_aws_zone      = local.final_region_config.zone
  final_instance_type = local.final_size_config.instance_type

  workspace_name = lower("coder-${data.coder_workspace_owner.me.name}-${data.coder_workspace.me.name}")
}

# =============================================================================
# AMI Lookup
# =============================================================================

data "aws_ami" "workspace" {
  most_recent = true

  filter {
    name   = "name"
    values = [var.ami_filter]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = [var.ami_owner]
}

# =============================================================================
# Coder Agent
# =============================================================================

resource "coder_agent" "main" {
  count = data.coder_workspace.me.start_count

  arch = "amd64"
  os   = "linux"
  auth = "aws-instance-identity"

  startup_script = var.env_config.startup_script

  env = merge(
    {
      GIT_AUTHOR_NAME     = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
      GIT_AUTHOR_EMAIL    = data.coder_workspace_owner.me.email
      GIT_COMMITTER_NAME  = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
      GIT_COMMITTER_EMAIL = data.coder_workspace_owner.me.email
    },
    var.env_config.env_vars
  )

  metadata {
    key          = "cpu"
    display_name = "CPU Usage"
    interval     = 5
    timeout      = 5
    script       = "coder stat cpu"
  }

  metadata {
    key          = "memory"
    display_name = "Memory Usage"
    interval     = 5
    timeout      = 5
    script       = "coder stat mem"
  }

  metadata {
    key          = "disk"
    display_name = "Disk Usage"
    interval     = 600
    timeout      = 30
    script       = "coder stat disk --path $HOME"
  }
}

# =============================================================================
# Cloud-Init
# =============================================================================

data "cloudinit_config" "workspace" {
  gzip          = false
  base64_encode = false
  boundary      = "//"

  part {
    filename     = "cloud-config.yaml"
    content_type = "text/cloud-config"
    content      = <<-YAML
      #cloud-config
      hostname: ${lower(data.coder_workspace.me.name)}
      users:
        - name: ${local.linux_user}
          sudo: ["ALL=(ALL) NOPASSWD:ALL"]
          groups: [sudo, docker]
          shell: /bin/bash
      packages:
        - git
        - curl
        - wget
        - unzip
        - htop
      package_update: true
      package_upgrade: false
    YAML
  }

  part {
    filename     = "init-coder.sh"
    content_type = "text/x-shellscript"
    content      = <<-BASH
      #!/bin/bash
      set -euo pipefail
      mkdir -p ${local.home_directory}
      chown ${local.linux_user}:${local.linux_user} ${local.home_directory}
      exec sudo -u ${local.linux_user} sh -c '${try(coder_agent.main[0].init_script, "echo No agent")}'
    BASH
  }
}

# =============================================================================
# EC2 Instance
# =============================================================================

resource "aws_instance" "workspace" {
  ami               = data.aws_ami.workspace.id
  availability_zone = local.final_aws_zone
  instance_type     = local.final_instance_type
  user_data         = data.cloudinit_config.workspace.rendered

  root_block_device {
    volume_size = local.final_disk_size
    volume_type = var.disk_config.type
    encrypted   = true

    tags = merge(var.instance_tags, {
      Name = "${local.workspace_name}-root"
    })
  }

  tags = merge(var.instance_tags, {
    Name              = local.workspace_name
    Coder_Provisioned = "true"
    Coder_Workspace   = data.coder_workspace.me.name
    Coder_Owner       = data.coder_workspace_owner.me.name
  })

  lifecycle {
    ignore_changes = [ami, user_data]
  }
}

# =============================================================================
# Instance State Management
# =============================================================================

resource "aws_ec2_instance_state" "workspace" {
  instance_id = aws_instance.workspace.id
  state       = data.coder_workspace.me.transition == "start" ? "running" : "stopped"
}

# =============================================================================
# Coder Metadata
# =============================================================================

resource "coder_metadata" "workspace" {
  resource_id = aws_instance.workspace.id

  item {
    key   = "Region"
    value = local.final_region_config.display
  }
  item {
    key   = "Size"
    value = local.final_size_config.display
  }
  item {
    key   = "Instance Type"
    value = local.final_instance_type
  }
  item {
    key   = "Disk"
    value = "${local.final_disk_size} GB"
  }
}
