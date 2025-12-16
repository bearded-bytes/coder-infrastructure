# =============================================================================
# AWS Backend Module - Variables
# =============================================================================
# This module accepts mappings and env_config from the calling template.
# =============================================================================

# =============================================================================
# MAPPINGS (Passed in from template)
# =============================================================================

variable "region_mappings" {
  description = "Map of abstract region names to AWS-specific configuration"
  type = map(object({
    value       = string           # AWS region code (e.g., "us-east-1")
    zone        = string           # Availability zone (e.g., "us-east-1a")
    display     = string           # Human-readable name
    description = optional(string, "")
  }))

  validation {
    condition     = length(var.region_mappings) > 0
    error_message = "At least one region mapping must be provided."
  }
}

variable "size_mappings" {
  description = "Map of abstract size names to AWS instance configuration"
  type = map(object({
    instance_type = string         # AWS instance type (e.g., "t3.medium")
    cpu           = number         # vCPU count (for display)
    memory        = number         # Memory in GB (for display)
    display       = string         # Human-readable name
    description   = optional(string, "")
  }))

  validation {
    condition     = length(var.size_mappings) > 0
    error_message = "At least one size mapping must be provided."
  }
}

variable "disk_config" {
  description = "Disk size constraints and defaults"
  type = object({
    min     = number
    max     = number
    default = number
    type    = optional(string, "gp3")
  })
  default = {
    min     = 20
    max     = 500
    default = 50
    type    = "gp3"
  }
}

variable "default_region" {
  description = "Default region key if not specified in env_config"
  type        = string
  default     = "us-east"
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
    resource_size  = optional(string)       # Key into size_mappings
    region         = optional(string)       # Key into region_mappings
    disk_size      = optional(number)       # GB
    startup_script = optional(string, "")
    env_vars       = optional(map(string), {})
  })
  default = {}
}

# =============================================================================
# AWS-SPECIFIC OPTIONS
# =============================================================================

variable "ami_filter" {
  description = "AMI name filter for workspace base image"
  type        = string
  default     = "ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"
}

variable "ami_owner" {
  description = "AMI owner ID"
  type        = string
  default     = "099720109477"  # Canonical
}

variable "instance_tags" {
  description = "Additional tags to apply to EC2 instances"
  type        = map(string)
  default     = {}
}

# =============================================================================
# RESOLVED VALUES
# =============================================================================

locals {
  # Resolve with defaults
  selected_region = coalesce(var.env_config.region, var.default_region)
  selected_size   = coalesce(var.env_config.resource_size, var.default_size)
  
  # Look up from mappings
  region_config   = var.region_mappings[local.selected_region]
  size_config     = var.size_mappings[local.selected_size]
  
  # AWS-specific values
  aws_region      = local.region_config.value
  aws_zone        = local.region_config.zone
  instance_type   = local.size_config.instance_type
  
  # Disk size with bounds
  requested_disk  = coalesce(var.env_config.disk_size, var.disk_config.default)
  disk_size       = min(max(local.requested_disk, var.disk_config.min), var.disk_config.max)
  
  # Standard paths
  linux_user      = "coder"
  home_directory  = "/home/coder"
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
