# =============================================================================
# Kubernetes Default Mappings
# =============================================================================
# Copy this file to your template directory and customize.
# These values are passed to the infrastructure module.
# =============================================================================

locals {
  # ---------------------------------------------------------------------------
  # REGIONS (Clusters / Node Pools)
  # ---------------------------------------------------------------------------
  # For single-cluster setups, you may only need "default".
  # For multi-cluster, map to different clusters or node selectors.
  # ---------------------------------------------------------------------------
  
  k8s_regions = {
    "default" = {
      value         = "default"
      display       = "Default Cluster"
      description   = "Primary development cluster"
      node_selector = {}
    }
    "us-east" = {
      value         = "us-east"
      display       = "US East Cluster"
      description   = "US East region cluster"
      node_selector = {}
    }
    "europe-west" = {
      value         = "europe"
      display       = "Europe Cluster"
      description   = "EU cluster - GDPR compliant"
      node_selector = {}
    }
  }

  # ---------------------------------------------------------------------------
  # SIZES
  # ---------------------------------------------------------------------------
  # requests = guaranteed resources
  # limits = burst capacity
  # ---------------------------------------------------------------------------
  
  k8s_sizes = {
    "small" = {
      cpu_request    = "500m"
      cpu_limit      = "2"
      memory_request = "1Gi"
      memory_limit   = "2Gi"
      cpu            = 2
      memory         = 2
      display        = "Small (2 vCPU, 2 GB)"
      description    = "Light development, documentation"
    }
    "medium" = {
      cpu_request    = "1"
      cpu_limit      = "2"
      memory_request = "2Gi"
      memory_limit   = "4Gi"
      cpu            = 2
      memory         = 4
      display        = "Medium (2 vCPU, 4 GB)"
      description    = "Standard development"
    }
    "large" = {
      cpu_request    = "2"
      cpu_limit      = "4"
      memory_request = "4Gi"
      memory_limit   = "8Gi"
      cpu            = 4
      memory         = 8
      display        = "Large (4 vCPU, 8 GB)"
      description    = "Memory-intensive work"
    }
    "xlarge" = {
      cpu_request    = "4"
      cpu_limit      = "8"
      memory_request = "8Gi"
      memory_limit   = "16Gi"
      cpu            = 8
      memory         = 16
      display        = "X-Large (8 vCPU, 16 GB)"
      description    = "Heavy compilation, large codebases"
    }
  }

  # ---------------------------------------------------------------------------
  # DISK (PVC)
  # ---------------------------------------------------------------------------
  
  k8s_disk = {
    min           = 5
    max           = 100
    default       = 10
    storage_class = ""  # Empty = cluster default
  }

  # ---------------------------------------------------------------------------
  # DEFAULTS
  # ---------------------------------------------------------------------------
  
  k8s_default_region = "default"
  k8s_default_size   = "medium"
}
