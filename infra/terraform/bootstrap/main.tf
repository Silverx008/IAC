# -----------------------------------------------------------------------------
# Bootstrap: everything that must exist BEFORE the CI pipeline can manage Azure.
#
#   1. Remote state  : resource group + storage account (Entra-auth only) + container
#   2. Lab boundary  : the single resource group the pipeline may write into
#   3. CI identities : two Entra apps trusted via GitHub OIDC (no secrets stored)
#                      - plan  : Reader on the lab RG        (runs on every PR)
#                      - apply : Contributor on the lab RG   (runs only via the
#                                gated "azure-lab" GitHub environment)
#   4. Cost guard    : subscription budget with email alerts
#
# Run ONCE by a human from Azure Cloud Shell. See docs/RUNBOOK-bootstrap.md.
# -----------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

resource "random_string" "suffix" {
  length  = 5
  special = false
  upper   = false
}

locals {
  tags = merge(
    {
      project    = "iac-lab"
      managed-by = "terraform"
      stack      = "bootstrap"
    },
    var.tags,
  )

  oidc_issuer   = "https://token.actions.githubusercontent.com"
  oidc_audience = "api://AzureADTokenExchange"
}

# --- 1. Remote state ---------------------------------------------------------

resource "azurerm_resource_group" "tfstate" {
  name     = "rg-${var.prefix}-tfstate"
  location = var.location
  tags     = local.tags
}

resource "azurerm_storage_account" "tfstate" {
  # 3-24 chars, lowercase alphanumeric, globally unique.
  name                     = substr("st${var.prefix}tf${random_string.suffix.result}", 0, 24)
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = azurerm_resource_group.tfstate.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false # Entra ID (RBAC) auth only — no account keys to leak.
  default_to_oauth_authentication = true

  blob_properties {
    versioning_enabled = true # every state write is recoverable

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  tags = local.tags
}

resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"

  # The data-plane role for the human running bootstrap must exist first.
  depends_on = [azurerm_role_assignment.state_operator]
}

# The human running bootstrap needs data-plane access to read/write state.
resource "azurerm_role_assignment" "state_operator" {
  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# --- 2. Lab boundary ---------------------------------------------------------

resource "azurerm_resource_group" "lab" {
  name     = "rg-${var.prefix}-lab"
  location = var.location
  tags     = merge(local.tags, { stack = "lab" })
}

# --- 3. CI identities (GitHub OIDC workload identity federation) --------------

resource "azuread_application" "ci" {
  for_each = toset(["plan", "apply"])

  display_name = "gh-${var.prefix}-${each.key}"
  owners       = [data.azurerm_client_config.current.object_id]
  notes        = "GitHub Actions ${each.key} identity for ${var.github_repository}. Managed by infra/terraform/bootstrap."
}

resource "azuread_service_principal" "ci" {
  for_each = azuread_application.ci

  client_id = each.value.client_id
  owners    = [data.azurerm_client_config.current.object_id]
}

# Which GitHub workflow runs may exchange their OIDC token for each identity.
# Subjects: https://docs.github.com/actions/security-for-github-actions/security-hardening-your-deployments/about-security-hardening-with-openid-connect
resource "azuread_application_federated_identity_credential" "plan_pull_request" {
  application_id = azuread_application.ci["plan"].id
  display_name   = "pull-request"
  description    = "terraform plan on pull requests"
  issuer         = local.oidc_issuer
  audiences      = [local.oidc_audience]
  subject        = "repo:${var.github_repository}:pull_request"
}

resource "azuread_application_federated_identity_credential" "plan_main" {
  application_id = azuread_application.ci["plan"].id
  display_name   = "branch-main"
  description    = "terraform plan on main (manual drift checks)"
  issuer         = local.oidc_issuer
  audiences      = [local.oidc_audience]
  subject        = "repo:${var.github_repository}:ref:refs/heads/main"
}

resource "azuread_application_federated_identity_credential" "apply_environment" {
  application_id = azuread_application.ci["apply"].id
  display_name   = "environment-${var.github_apply_environment}"
  description    = "terraform apply, only from the gated GitHub environment"
  issuer         = local.oidc_issuer
  audiences      = [local.oidc_audience]
  subject        = "repo:${var.github_repository}:environment:${var.github_apply_environment}"
}

# Least privilege: the pipeline can only touch the lab resource group.
resource "azurerm_role_assignment" "plan_lab_reader" {
  scope                = azurerm_resource_group.lab.id
  role_definition_name = "Reader"
  principal_id         = azuread_service_principal.ci["plan"].object_id
}

resource "azurerm_role_assignment" "apply_lab_contributor" {
  scope                = azurerm_resource_group.lab.id
  role_definition_name = "Contributor"
  principal_id         = azuread_service_principal.ci["apply"].object_id
}

# Both identities need state access (plan takes a lease/lock on the state blob).
resource "azurerm_role_assignment" "ci_state" {
  for_each = azuread_service_principal.ci

  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = each.value.object_id
}

# --- 4. Cost guard ------------------------------------------------------------

resource "azurerm_consumption_budget_subscription" "lab" {
  name            = "budget-${var.prefix}-monthly"
  subscription_id = data.azurerm_subscription.current.id
  amount          = var.budget_amount
  time_grain      = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", plantimestamp())
  }

  dynamic "notification" {
    for_each = { actual50 = 50, actual80 = 80, actual100 = 100 }

    content {
      enabled        = true
      threshold      = notification.value
      threshold_type = "Actual"
      operator       = "GreaterThanOrEqualTo"
      contact_emails = var.budget_contact_emails
    }
  }

  notification {
    enabled        = true
    threshold      = 100
    threshold_type = "Forecasted"
    operator       = "GreaterThanOrEqualTo"
    contact_emails = var.budget_contact_emails
  }

  lifecycle {
    # start_date is computed from "now"; don't churn it on every plan.
    ignore_changes = [time_period]
  }
}
