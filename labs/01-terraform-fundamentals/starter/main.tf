# Lab 01 starter: pure-local Terraform. No cloud account, no cost.
# Runs anywhere Terraform runs: a Claude Code cloud session, Azure Cloud Shell,
# a laptop. Work through ../README.md; it tells you what to change and when.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

variable "facts_file" {
  description = "The lab Source of Truth."
  type        = string
  default     = "../../../lab/facts.yaml"
}

locals {
  facts = yamldecode(file(var.facts_file))

  # Expression practice: derive a host address for every Proxmox-internal VLAN.
  # cidrhost("10.50.10.0/24", 1) == "10.50.10.1": the conventional gateway.
  vlan_gateways = {
    for v in local.facts.proxmox_internal.vlans :
    v.name => {
      vid     = v.vid
      gateway = cidrhost(v.prefix, 1)
    }
  }
}

# A resource with real state: Terraform remembers the value between runs.
resource "random_pet" "lab_name" {
  length = 2
}

# A resource that writes a file. Delete the file by hand, run plan, and watch
# Terraform notice the drift.
resource "local_file" "ip_plan" {
  filename = "${path.module}/out/ip-plan.md"
  content = join("\n", concat(
    [
      "# IP plan for ${random_pet.lab_name.id}",
      "",
      "| VLAN | Name | Gateway |",
      "|------|------|---------|",
    ],
    [for name, v in local.vlan_gateways : "| ${v.vid} | ${name} | ${v.gateway} |"],
    [""],
  ))
}

output "lab_name" {
  value = random_pet.lab_name.id
}

output "vlan_gateways" {
  value = local.vlan_gateways
}
