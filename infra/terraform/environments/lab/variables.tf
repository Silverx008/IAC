variable "subscription_id" {
  description = "Azure subscription ID. In CI it comes from the AZURE_SUBSCRIPTION_ID repository variable."
  type        = string
}

variable "lab_resource_group" {
  description = "Name of the lab resource group created by infra/terraform/bootstrap."
  type        = string
}

variable "facts_file" {
  description = "Path to the lab facts file (the interim Source of Truth)."
  type        = string
  default     = "../../../../lab/facts.yaml"
}
