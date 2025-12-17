# =============================================================================
# Kubernetes Backend Module - Variables
# =============================================================================
# Supports raw CPU/memory parameters (K8s-native approach).
# =============================================================================

terraform {
  required_providers {
    coder = {
      source  = "coder/coder"
      version = ">=2.4.0"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

# =============================================================================
# RESOURCE LIMITS (Raw CPU/Memory)
# =============================================================================

variable "cpu_limits" {
  description = "CPU parameter configuration (cores)"
  type = object({
    min     = number
    max     = number
    default = number
  })
  default = {
    min     = 1
    max     = 8
    default = 2
  }
}

variable "memory_limits" {
  description = "Memory parameter configuration (GB)"
  type = object({
    min     = number
    max     = number
    default = number
  })
  default = {
    min     = 2
    max     = 16
    default = 4
  }
}

variable "disk_config" {
  description = "Disk/PVC configuration"
  type = object({
    min           = number
    max           = number
    default       = number
    storage_class = optional(string, "")
  })
  default = {
    min           = 1
    max           = 100
    default       = 10
    storage_class = ""
  }
}

# =============================================================================
# ENVIRONMENT CONFIG
# =============================================================================

variable "env_config" {
  description = "Environment configuration from the template"
  type = object({
    startup_script          = optional(string, "")
    startup_script_behavior = optional(string, "non-blocking")
    env_vars                = optional(map(string), {})
    
    display_apps = optional(object({
      vscode          = optional(bool, true)
      vscode_insiders = optional(bool, false)
      web_terminal    = optional(bool, true)
      ssh_helper      = optional(bool, false)
    }), {
      vscode          = true
      vscode_insiders = false
      web_terminal    = true
      ssh_helper      = false
    })
  })
  default = {}
}

# =============================================================================
# KUBERNETES OPTIONS
# =============================================================================

variable "namespace" {
  description = "Kubernetes namespace for workspaces"
  type        = string
}

variable "use_kubeconfig" {
  description = "Use local kubeconfig (true) or in-cluster auth (false)"
  type        = bool
  default     = false
}

variable "image" {
  description = "Container image for workspaces"
  type = object({
    repository = string
    tag        = string
  })
  default = {
    repository = "codercom/enterprise-base"
    tag        = "ubuntu"
  }
}

variable "labels" {
  description = "Additional labels for K8s resources"
  type        = map(string)
  default     = {}
}

# =============================================================================
# COMPUTED LOCALS
# =============================================================================

locals {
  home_directory = "/home/coder"
  linux_user     = "coder"
  run_as_user    = 1000
  run_as_group   = 1000
  fs_group       = 1000
}
