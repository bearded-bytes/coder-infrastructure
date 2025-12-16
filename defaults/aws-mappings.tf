# =============================================================================
# AWS Default Mappings
# =============================================================================
# Copy this file to your template directory and customize.
# These values are passed to the infrastructure module.
# =============================================================================

locals {
  # ---------------------------------------------------------------------------
  # REGIONS
  # ---------------------------------------------------------------------------
  # Add/remove regions based on your organization's needs.
  # Key = abstract name (used in env_config.region)
  # ---------------------------------------------------------------------------
  
  aws_regions = {
    "us-east" = {
      value       = "us-east-1"
      zone        = "us-east-1a"
      display     = "US East (N. Virginia)"
      description = "Primary US region"
    }
    "us-west" = {
      value       = "us-west-2"
      zone        = "us-west-2a"
      display     = "US West (Oregon)"
      description = "West coast region"
    }
    "europe-west" = {
      value       = "eu-west-1"
      zone        = "eu-west-1a"
      display     = "Europe (Ireland)"
      description = "Primary EU region"
    }
    "europe-central" = {
      value       = "eu-central-1"
      zone        = "eu-central-1a"
      display     = "Europe (Frankfurt)"
      description = "Central EU - German data residency"
    }
  }

  # ---------------------------------------------------------------------------
  # SIZES
  # ---------------------------------------------------------------------------
  # Customize instance types for your organization.
  # Keep keys consistent across backends for portability.
  # ---------------------------------------------------------------------------
  
  aws_sizes = {
    "small" = {
      instance_type = "t3.small"
      cpu           = 2
      memory        = 2
      display       = "Small (2 vCPU, 2 GB)"
      description   = "Light development, documentation"
    }
    "medium" = {
      instance_type = "t3.medium"
      cpu           = 2
      memory        = 4
      display       = "Medium (2 vCPU, 4 GB)"
      description   = "Standard development"
    }
    "large" = {
      instance_type = "t3.large"
      cpu           = 2
      memory        = 8
      display       = "Large (2 vCPU, 8 GB)"
      description   = "Memory-intensive work"
    }
    "xlarge" = {
      instance_type = "t3.xlarge"
      cpu           = 4
      memory        = 16
      display       = "X-Large (4 vCPU, 16 GB)"
      description   = "Heavy compilation, large codebases"
    }
  }

  # ---------------------------------------------------------------------------
  # DISK
  # ---------------------------------------------------------------------------
  
  aws_disk = {
    min     = 20
    max     = 500
    default = 50
    type    = "gp3"
  }

  # ---------------------------------------------------------------------------
  # DEFAULTS
  # ---------------------------------------------------------------------------
  
  aws_default_region = "us-east"
  aws_default_size   = "medium"
}
