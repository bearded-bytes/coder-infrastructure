# =============================================================================
# Kubernetes Backend Module - Outputs
# =============================================================================

output "agent_id" {
  description = "The coder_agent ID for attaching modules and apps"
  value       = coder_agent.main.id
}

output "agent_name" {
  description = "The coder_agent name"
  value       = "main"
}

output "agent_token" {
  description = "The agent token"
  value       = coder_agent.main.token
  sensitive   = true
}

output "agent_init_script" {
  description = "The agent init script"
  value       = coder_agent.main.init_script
}

output "home_directory" {
  description = "Path to the persistent home directory"
  value       = local.home_directory
}

output "workspace_owner" {
  description = "Workspace owner username"
  value       = data.coder_workspace_owner.me.name
}

output "workspace_owner_email" {
  description = "Workspace owner email"
  value       = data.coder_workspace_owner.me.email
}

output "workspace_owner_name" {
  description = "Workspace owner full name"
  value       = data.coder_workspace_owner.me.full_name
}

output "workspace_name" {
  description = "Workspace name"
  value       = data.coder_workspace.me.name
}

output "workspace_id" {
  description = "Workspace ID"
  value       = data.coder_workspace.me.id
}

output "workspace_access_url" {
  description = "Workspace access URL"
  value       = data.coder_workspace.me.access_url
}

output "workspace_start_count" {
  description = "Workspace start count (for conditional resource creation)"
  value       = data.coder_workspace.me.start_count
}

output "namespace" {
  description = "Kubernetes namespace"
  value       = var.namespace
}
