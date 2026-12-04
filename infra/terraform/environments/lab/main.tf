# -----------------------------------------------------------------------------
# Lab environment — Phase 2 baseline: the lab network, driven by lab/facts.yaml.
#
# Everything here is free (VNets, subnets and NSGs cost nothing), which makes it
# a safe first trip through the full pipeline: PR -> plan -> approve -> apply.
# Later phases add VMs (NetBox, Proxmox) on top of these subnets.
# -----------------------------------------------------------------------------

locals {
  facts  = yamldecode(file(var.facts_file))
  prefix = local.facts.naming.prefix

  tags = {
    project    = "iac-lab"
    managed-by = "terraform"
    stack      = "lab"
  }
}

# The resource group is owned by the bootstrap stack (it defines the pipeline's
# permission boundary), so this stack only reads it.
data "azurerm_resource_group" "lab" {
  name = var.lab_resource_group
}

module "network" {
  source = "../../modules/azure-lab-network"

  name                = "vnet-${local.prefix}-${local.facts.network.vnet.name}"
  resource_group_name = data.azurerm_resource_group.lab.name
  location            = data.azurerm_resource_group.lab.location
  address_space       = [local.facts.network.vnet.address_space]
  subnets             = { for name, s in local.facts.network.subnets : name => s.prefix }
  tags                = local.tags
}
