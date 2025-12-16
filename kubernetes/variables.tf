# =============================================================================
# Kubernetes Backend Module - Variables
# =============================================================================

# =============================================================================
# MAPPINGS (Passed in from template)
# =============================================================================

variable "region_mappings" {
  description = "Map of abstract region names to K8s-specific configuration (cluster/node targeting)"
  type = map(object({
    value         = string                    # Identifier
    display       = string                    # Human-readable name
    description   = optional(string, "")
    node_selector = optional(map(string), {}) # Optional node selector labels
  }))

  validation {
    condition     = length(var.region_mappings) > 0
    error_message = "At least one region mapping must be provided."
  }
}

variable "size_mappings" {
  description = "Map of abstract size names to K8s resource configuration"
  type = map(object({
    cpu_request    = string        # e.g., "500m", "1", "2"
    cpu_limit      = string
    memory_request = string        # e.g., "1Gi", "2Gi"
    memory_limit   = string
    cpu            = number        # For display (cores)
    memory         = number        # For display (GB)
    display        = string
    description    = optional(string, "")
    gpu_limit      = optional(string)  # e.g., "1" for nvidia.com/gpu
  }))

  validation {
    condition     = length(var.size_mappings) > 0
    error_message = "At least one size mapping must be provided."
  }
}

variable "disk_config" {
  description = "PVC size constraints and defaults"
  type = object({
    min           = number
    max           = number
    default       = number
    storage_class = optional(string, "")  # Empty = cluster default
  })
  default = {
    min           = 5
    max           = 100
    default       = 10
    storage_class = ""
  }
}

variable "default_region" {
  description = "Default region key if not specified in env_config"
  type        = string
  default     = "default"
}

variable "default_size" {
  description = "Default size key if not specified in env_config"
  type        = string
  default     = "medium"
}

# =============================================================================
# ENVIRONMENT CONFIG (Passed in from template)
# =============================================================================

variable "env_config" {
  description = "Environment configuration from the template"
  type = object({
    resource_size  = optional(string)
    region         = optional(string)
    disk_size      = optional(number)
    startup_script = optional(string, "")
    env_vars       = optional(map(string), {})
  })
  default = {}
}

# =============================================================================
# KUBERNETES-SPECIFIC OPTIONS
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

variable "service_account" {
  description = "Service account for workspace pods (empty = default)"
  type        = string
  default     = ""
}

variable "labels" {
  description = "Additional labels to apply to resources"
  type        = map(string)
  default     = {}
}

# =============================================================================
# RESOLVED VALUES
# =============================================================================

locals {
  selected_region = coalesce(var.env_config.region, var.default_region)
  selected_size   = coalesce(var.env_config.resource_size, var.default_size)

  region_config = var.region_mappings[local.selected_region]
  size_config   = var.size_mappings[local.selected_size]

  requested_disk = coalesce(var.env_config.disk_size, var.disk_config.default)
  disk_size      = min(max(local.requested_disk, var.disk_config.min), var.disk_config.max)

  linux_user     = "coder"
  home_directory = "/home/coder"
  
  run_as_user  = 1000
  run_as_group = 1000
  fs_group     = 1000
}

# =============================================================================
# VALIDATION
# =============================================================================

resource "terraform_data" "validate_region" {
  lifecycle {
    precondition {
      condition     = contains(keys(var.region_mappings), local.selected_region)
      error_message = "Invalid region '${local.selected_region}'. Available: ${join(", ", keys(var.region_mappings))}"
    }
  }
}

resource "terraform_data" "validate_size" {
  lifecycle {
    precondition {
      condition     = contains(keys(var.size_mappings), local.selected_size)
      error_message = "Invalid size '${local.selected_size}'. Available: ${join(", ", keys(var.size_mappings))}"
    }
  }
}
