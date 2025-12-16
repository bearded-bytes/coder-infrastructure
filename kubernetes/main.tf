# =============================================================================
# Kubernetes Backend Module - Main Implementation
# =============================================================================

terraform {
  required_providers {
    coder = {
      source = "coder/coder"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

# =============================================================================
# Providers
# =============================================================================

provider "kubernetes" {
  config_path = var.use_kubeconfig ? "~/.kube/config" : null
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
  display_name = "Cluster"
  description  = "Which cluster to deploy in"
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
  description  = "Resource allocation"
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
  display_name = "Home Disk Size (GB)"
  description  = "Persistent storage for home directory"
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
# Final Resolution
# =============================================================================

locals {
  final_region    = coalesce(try(data.coder_parameter.region.value, null), local.selected_region)
  final_size      = coalesce(try(data.coder_parameter.size.value, null), local.selected_size)
  final_disk_size = coalesce(try(tonumber(data.coder_parameter.disk_size.value), null), local.disk_size)

  final_region_config = var.region_mappings[local.final_region]
  final_size_config   = var.size_mappings[local.final_size]

  workspace_name = lower("coder-${data.coder_workspace_owner.me.name}-${data.coder_workspace.me.name}")

  common_labels = merge(var.labels, {
    "app.kubernetes.io/name"       = "coder-workspace"
    "app.kubernetes.io/instance"   = local.workspace_name
    "app.kubernetes.io/managed-by" = "coder"
    "com.coder.resource"           = "true"
    "com.coder.workspace.id"       = data.coder_workspace.me.id
    "com.coder.workspace.name"     = data.coder_workspace.me.name
    "com.coder.user.id"            = data.coder_workspace_owner.me.id
    "com.coder.user.username"      = data.coder_workspace_owner.me.name
  })

  common_annotations = {
    "com.coder.user.email" = data.coder_workspace_owner.me.email
  }
}

# =============================================================================
# Coder Agent
# =============================================================================

resource "coder_agent" "main" {
  arch = "amd64"
  os   = "linux"
  auth = "token"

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
# Persistent Volume Claim
# =============================================================================

resource "kubernetes_persistent_volume_claim" "home" {
  metadata {
    name        = "${local.workspace_name}-home"
    namespace   = var.namespace
    labels      = local.common_labels
    annotations = local.common_annotations
  }

  wait_until_bound = false

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = var.disk_config.storage_class != "" ? var.disk_config.storage_class : null

    resources {
      requests = {
        storage = "${local.final_disk_size}Gi"
      }
    }
  }
}

# =============================================================================
# Deployment
# =============================================================================

resource "kubernetes_deployment" "workspace" {
  count            = data.coder_workspace.me.start_count
  depends_on       = [kubernetes_persistent_volume_claim.home]
  wait_for_rollout = false

  metadata {
    name        = local.workspace_name
    namespace   = var.namespace
    labels      = local.common_labels
    annotations = local.common_annotations
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        "app.kubernetes.io/name"     = "coder-workspace"
        "app.kubernetes.io/instance" = local.workspace_name
      }
    }

    strategy {
      type = "Recreate"
    }

    template {
      metadata {
        labels      = local.common_labels
        annotations = local.common_annotations
      }

      spec {
        security_context {
          run_as_user     = local.run_as_user
          run_as_group    = local.run_as_group
          fs_group        = local.fs_group
          run_as_non_root = true
        }

        service_account_name = var.service_account != "" ? var.service_account : null

        # Node selector from region mapping
        dynamic "node_selector" {
          for_each = length(local.final_region_config.node_selector) > 0 ? [local.final_region_config.node_selector] : []
          content {
            # This is a simplification - actual implementation would need proper iteration
          }
        }

        container {
          name              = "dev"
          image             = "${var.image.repository}:${var.image.tag}"
          image_pull_policy = "Always"
          command           = ["sh", "-c", coder_agent.main.init_script]

          security_context {
            run_as_user                = local.run_as_user
            allow_privilege_escalation = false
          }

          env {
            name  = "CODER_AGENT_TOKEN"
            value = coder_agent.main.token
          }

          resources {
            requests = {
              cpu    = local.final_size_config.cpu_request
              memory = local.final_size_config.memory_request
            }
            limits = {
              cpu    = local.final_size_config.cpu_limit
              memory = local.final_size_config.memory_limit
            }
          }

          volume_mount {
            name       = "home"
            mount_path = local.home_directory
            read_only  = false
          }
        }

        volume {
          name = "home"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.home.metadata[0].name
            read_only  = false
          }
        }

        affinity {
          pod_anti_affinity {
            preferred_during_scheduling_ignored_during_execution {
              weight = 1
              pod_affinity_term {
                topology_key = "kubernetes.io/hostname"
                label_selector {
                  match_expressions {
                    key      = "app.kubernetes.io/name"
                    operator = "In"
                    values   = ["coder-workspace"]
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

# =============================================================================
# Coder Metadata
# =============================================================================

resource "coder_metadata" "workspace" {
  count       = data.coder_workspace.me.start_count
  resource_id = kubernetes_deployment.workspace[0].id

  item {
    key   = "Cluster"
    value = local.final_region_config.display
  }
  item {
    key   = "Size"
    value = local.final_size_config.display
  }
  item {
    key   = "Namespace"
    value = var.namespace
  }
}

resource "coder_metadata" "volume" {
  resource_id = kubernetes_persistent_volume_claim.home.id

  item {
    key   = "Size"
    value = "${local.final_disk_size} GB"
  }
}
