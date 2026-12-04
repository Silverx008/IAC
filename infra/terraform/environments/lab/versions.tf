terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }

  # Partial backend configuration: the values come from backend.hcl locally,
  # or from -backend-config flags in CI (.github/workflows/terraform-lab.yml).
  backend "azurerm" {}
}

provider "azurerm" {
  features {}

  subscription_id = var.subscription_id

  # The pipeline identity is scoped to one resource group, so it cannot
  # register resource providers subscription-wide. Register them once by hand
  # (docs/RUNBOOK-bootstrap.md) and tell the provider not to try.
  resource_provider_registrations = "none"
}
