# =============================================================================
# AWS Backend Module - Outputs
# =============================================================================

output "agent_id" {
  description = "The coder_agent ID for attaching modules and apps"
  value       = try(coder_agent.main[0].id, null)
}

output "agent_name" {
  description = "The coder_agent name for JetBrains and similar modules"
  value       = "main"
}

output "agent_token" {
  description = "The agent token (for modules that need it)"
  value       = try(coder_agent.main[0].token, null)
  sensitive   = true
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

output "instance_id" {
  description = "AWS instance ID"
  value       = aws_instance.workspace.id
}
