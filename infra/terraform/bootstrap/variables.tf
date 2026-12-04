variable "subscription_id" {
  description = "Azure subscription ID that hosts the lab. Find it with: az account show --query id -o tsv"
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.subscription_id))
    error_message = "subscription_id must be a GUID."
  }
}

variable "location" {
  description = "Azure region for all bootstrap resources. Keep it identical to lab/facts.yaml -> azure.location."
  type        = string
  default     = "westeurope"
}

variable "prefix" {
  description = "Short naming prefix (lowercase letters/digits, 2-8 chars). Keep it identical to lab/facts.yaml -> naming.prefix."
  type        = string
  default     = "iaclab"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,7}$", var.prefix))
    error_message = "prefix must be 2-8 chars, lowercase letters/digits, starting with a letter."
  }
}

variable "github_repository" {
  description = "GitHub repository in owner/name form, EXACTLY as GitHub spells it (OIDC subjects are case-sensitive)."
  type        = string
  default     = "Silverx008/IAC"
}

variable "github_apply_environment" {
  description = "GitHub Actions environment name that gates applies (must match .github/workflows/terraform-lab.yml)."
  type        = string
  default     = "azure-lab"
}

variable "budget_amount" {
  description = "Monthly subscription budget in the billing currency. Alerts fire at 50/80/100% actual and 100% forecast."
  type        = number
  default     = 50
}

variable "budget_contact_emails" {
  description = "Email addresses that receive budget alerts."
  type        = list(string)

  validation {
    condition     = length(var.budget_contact_emails) > 0
    error_message = "Provide at least one email address for budget alerts."
  }
}

variable "tags" {
  description = "Extra tags merged onto every resource."
  type        = map(string)
  default     = {}
}
