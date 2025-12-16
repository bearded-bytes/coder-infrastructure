# =============================================================================
# Kubernetes Backend Module - Main Implementation
# =============================================================================

# =============================================================================
# Providers (configured by calling module)
# =============================================================================

provider "kubernetes" {
  config_path = var.use_kubeconfig ? "~/.kube/config" : null
}

# =============================================================================
# Coder Data Sources
# =============================================================================

data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

# =============================================================================
# Coder Parameters
# =============================================================================

data "coder_parameter" "cpu" {
  name         = "cpu"
  display_name = "CPU cores"
  type         = "number"
  description  = "CPU cores for your workspace"
  icon         = "https://png.pngtree.com/png-clipart/20191122/original/pngtree-processor-icon-png-image_5165793.jpg"
  mutable      = true
  default      = var.cpu_limits.default
  order        = 1

  validation {
    min = var.cpu_limits.min
    max = var.cpu_limits.max
  }
}

data "coder_parameter" "memory" {
  name         = "memory"
  display_name = "Memory (GB)"
  type         = "number"
  description  = "Memory in GB for your workspace"
  icon         = "https://www.vhv.rs/dpng/d/33-338595_random-access-memory-logo-hd-png-download.png"
  mutable      = true
  default      = var.memory_limits.default
  order        = 2

  validation {
    min = var.memory_limits.min
    max = var.memory_limits.max
  }
}

data "coder_parameter" "home_disk_size" {
  name         = "home_disk_size"
  display_name = "Home disk size"
  description  = "The size of the home disk in GB"
  default      = tostring(var.disk_config.default)
  type         = "number"
  icon         = "/emojis/1f4be.png"
  mutable      = false
  order        = 3

  validation {
    min = var.disk_config.min
    max = var.disk_config.max
  }
}

# =============================================================================
# Resource Resolution
# =============================================================================

locals {
  final_cpu            = tostring(data.coder_parameter.cpu.value)
  final_memory         = "${data.coder_parameter.memory.value}Gi"
  final_cpu_request    = "250m"
  final_memory_request = "512Mi"
  final_disk_size      = tonumber(data.coder_parameter.home_disk_size.value)

  workspace_name = "coder-${data.coder_workspace.me.id}"

  common_labels = merge(var.labels, {
    "app.kubernetes.io/name"     = "coder-workspace"
    "app.kubernetes.io/instance" = "coder-workspace-${data.coder_workspace.me.id}"
    "app.kubernetes.io/part-of"  = "coder"
    "com.coder.resource"         = "true"
    "com.coder.workspace.id"     = data.coder_workspace.me.id
    "com.coder.workspace.name"   = data.coder_workspace.me.name
    "com.coder.user.id"          = data.coder_workspace_owner.me.id
    "com.coder.user.username"    = data.coder_workspace_owner.me.name
  })

  common_annotations = {
    "com.coder.user.email" = data.coder_workspace_owner.me.email
  }
}

# =============================================================================
# Coder Agent
# =============================================================================

resource "coder_agent" "main" {
  os   = "linux"
  arch = "amd64"

  display_apps {
    vscode          = var.env_config.display_apps.vscode
    vscode_insiders = var.env_config.display_apps.vscode_insiders
    web_terminal    = var.env_config.display_apps.web_terminal
    ssh_helper      = var.env_config.display_apps.ssh_helper
  }

  startup_script          = var.env_config.startup_script
  startup_script_behavior = var.env_config.startup_script_behavior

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
    display_name = "CPU Usage"
    key          = "0_cpu_usage"
    script       = "coder stat cpu"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "RAM Usage"
    key          = "1_ram_usage"
    script       = "coder stat mem"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Home Disk"
    key          = "3_home_disk"
    script       = "coder stat disk --path $HOME"
    interval     = 60
    timeout      = 1
  }

  metadata {
    display_name = "CPU Usage (Host)"
    key          = "4_cpu_usage_host"
    script       = "coder stat cpu --host"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Memory Usage (Host)"
    key          = "5_mem_usage_host"
    script       = "coder stat mem --host"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Load Average (Host)"
    key          = "6_load_host"
    script       = <<-EOT
      echo "`cat /proc/loadavg | awk '{ print $1 }'` `nproc`" | awk '{ printf "%0.2f", $1/$2 }'
    EOT
    interval     = 60
    timeout      = 1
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

resource "kubernetes_deployment" "main" {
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
        "app.kubernetes.io/instance" = "coder-workspace-${data.coder_workspace.me.id}"
        "app.kubernetes.io/part-of"  = "coder"
        "com.coder.resource"         = "true"
        "com.coder.workspace.id"     = data.coder_workspace.me.id
        "com.coder.workspace.name"   = data.coder_workspace.me.name
        "com.coder.user.id"          = data.coder_workspace_owner.me.id
        "com.coder.user.username"    = data.coder_workspace_owner.me.name
      }
    }

    strategy {
      type = "Recreate"
    }

    template {
      metadata {
        labels = local.common_labels
      }

      spec {
        security_context {
          run_as_user     = local.run_as_user
          fs_group        = local.fs_group
          run_as_non_root = true
        }

        container {
          name              = "dev"
          image             = "${var.image.repository}:${var.image.tag}"
          image_pull_policy = "Always"
          command           = ["sh", "-c", coder_agent.main.init_script]

          security_context {
            run_as_user = local.run_as_user
          }

          env {
            name  = "CODER_AGENT_TOKEN"
            value = coder_agent.main.token
          }

          resources {
            requests = {
              cpu    = local.final_cpu_request
              memory = local.final_memory_request
            }
            limits = {
              cpu    = local.final_cpu
              memory = local.final_memory
            }
          }

          volume_mount {
            mount_path = local.home_directory
            name       = "home"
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
