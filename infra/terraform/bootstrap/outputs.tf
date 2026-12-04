output "tfstate_resource_group" {
  value = azurerm_resource_group.tfstate.name
}

output "tfstate_storage_account" {
  value = azurerm_storage_account.tfstate.name
}

output "tfstate_container" {
  value = azurerm_storage_container.tfstate.name
}

output "lab_resource_group" {
  value = azurerm_resource_group.lab.name
}

output "ci_client_ids" {
  description = "Application (client) IDs of the GitHub Actions identities. Not secrets."
  value       = { for k, app in azuread_application.ci : k => app.client_id }
}

output "backend_hcl_bootstrap" {
  description = "Paste into infra/terraform/bootstrap/backend.hcl to migrate bootstrap state (runbook step 5)."
  value       = <<-EOT
    resource_group_name  = "${azurerm_resource_group.tfstate.name}"
    storage_account_name = "${azurerm_storage_account.tfstate.name}"
    container_name       = "${azurerm_storage_container.tfstate.name}"
    key                  = "bootstrap.tfstate"
    use_azuread_auth     = true
  EOT
}

output "github_variables_commands" {
  description = "Run these (gh CLI, e.g. in Cloud Shell) to hand the pipeline its non-secret configuration."
  value       = <<-EOT
    gh variable set AZURE_TENANT_ID       --repo ${var.github_repository} --body "${data.azurerm_client_config.current.tenant_id}"
    gh variable set AZURE_SUBSCRIPTION_ID --repo ${var.github_repository} --body "${var.subscription_id}"
    gh variable set AZURE_CLIENT_ID_PLAN  --repo ${var.github_repository} --body "${azuread_application.ci["plan"].client_id}"
    gh variable set AZURE_CLIENT_ID_APPLY --repo ${var.github_repository} --body "${azuread_application.ci["apply"].client_id}"
    gh variable set TFSTATE_RESOURCE_GROUP --repo ${var.github_repository} --body "${azurerm_resource_group.tfstate.name}"
    gh variable set TFSTATE_STORAGE_ACCOUNT --repo ${var.github_repository} --body "${azurerm_storage_account.tfstate.name}"
    gh variable set LAB_RESOURCE_GROUP    --repo ${var.github_repository} --body "${azurerm_resource_group.lab.name}"
  EOT
}
