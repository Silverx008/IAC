terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.10"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }

  # Bootstrap starts with LOCAL state (chicken-and-egg: the remote backend does
  # not exist yet). After the first apply, migrate it into the storage account
  # this stack creates — see docs/RUNBOOK-bootstrap.md, step 5.
}

provider "azurerm" {
  features {}

  subscription_id = var.subscription_id

  # The state storage account has shared-key access disabled, so the provider
  # must talk to the data plane with Entra ID tokens instead of account keys.
  storage_use_azuread = true
}

provider "azuread" {}
