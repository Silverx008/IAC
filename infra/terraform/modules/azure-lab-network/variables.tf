variable "name" {
  description = "VNet name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to deploy into."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "address_space" {
  description = "VNet address space(s), CIDR notation."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.address_space : can(cidrhost(c, 0))])
    error_message = "Every address_space entry must be a valid CIDR."
  }
}

variable "subnets" {
  description = "Map of subnet short name => CIDR prefix. Each gets an NSG named nsg-<name>."
  type        = map(string)

  validation {
    condition     = alltrue([for c in values(var.subnets) : can(cidrhost(c, 0))])
    error_message = "Every subnet prefix must be a valid CIDR."
  }
}

variable "tags" {
  description = "Tags applied to taggable resources."
  type        = map(string)
  default     = {}
}
