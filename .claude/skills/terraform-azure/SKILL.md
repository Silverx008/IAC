---
name: terraform-azure
description: Writing, reviewing and planning Terraform for this repo's Azure lab. Use for any change under infra/terraform/ — azurerm/azuread resources, modules, the remote state backend, variables/outputs, lab/facts.yaml-driven config, terraform fmt/validate/tflint/plan, reading plan output, or the terraform-lab GitHub Actions pipeline.
---

# Terraform on Azure

## Layout (don't invent new top-level folders)

```
infra/terraform/
├── bootstrap/                 # human-run once in Cloud Shell: state, CI identities, budget
├── environments/lab/          # the only stack the pipeline applies; reads lab/facts.yaml
└── modules/<name>/            # reusable, no provider/backend blocks, versions.tf with ranges
```

- New Azure capability → a **module** in `modules/`, instantiated from `environments/lab/main.tf`.
- Module files: `main.tf`, `variables.tf` (with `description` + `type`, `validation` where it
  helps), `outputs.tf`, `versions.tf`. Add a `README.md` once it has more than 3 inputs.
- Non-secret, human-meaningful values (CIDRs, names, VLANs) belong in `lab/facts.yaml`, not in
  `.tf` defaults. Secrets are never in the repo; pass them via CI variables and sensitive vars.

## Conventions

- Provider pins: `azurerm ~> 5.16`, `azuread ~> 3.10` in root stacks; modules use `>= 5.0, < 6.0`.
  Commit `.terraform.lock.hcl` for root stacks.
- Naming: `<type-abbrev>-<prefix>-<purpose>` (e.g. `vnet-iaclab-lab`, `nsg-mgmt`), following
  Microsoft's [abbreviation list](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations).
  Storage accounts: lowercase alphanumeric, 3–24 chars.
- Tags on every taggable resource: `project`, `managed-by = "terraform"`, `stack`.
- Prefer `for_each` over `count` for anything with identity (subnets, NSGs).
- The pipeline identity has **Contributor on `rg-iaclab-lab` only**. Anything outside that RG
  (new RGs, role assignments, provider registration, Entra objects) belongs in `bootstrap/` and is
  applied by the human.

## azurerm 5.x notes

- `subscription_id` is required in the provider block (variable, fed from CI).
- `resource_provider_registrations = "none"` in `environments/lab`, because the RG-scoped identity
  can't register providers. Registration is done once in the bootstrap runbook.
- Storage containers take `storage_account_id`, not `storage_account_name`.
- When shared-key access is disabled, set `storage_use_azuread = true` in the provider block and
  `use_azuread_auth = true` in the backend.
- Unsure about an argument? Check the provider docs for the **pinned** version (or the Terraform
  MCP server if configured) instead of relying on memory. Arguments change between majors.

## Gates (in this order, every change)

1. `terraform fmt -recursive`
2. `terraform init -backend=false && terraform validate` in each touched root
3. `tflint --recursive` (config in `.tflint.hcl`)
4. Open a PR. CI runs the checks above plus checkov, and **terraform-lab** posts a real plan
   using the read-only `plan` identity.
5. Present the plan to the user as an **impact summary**: counts by action, every replace or
   destroy called out explicitly, cost-bearing resources named.
6. Apply happens only by the human triggering `terraform-lab` with `action: apply` and approving
   the `azure-lab` environment. **Never run `terraform apply` from a session** (the hook blocks
   it outside `labs/`).

The Claude session has no Azure credentials, so a local `terraform plan` against
`environments/lab` can't authenticate. Use `validate` locally and let CI produce the plan.

## Reviewing a plan: red flags

- `-/+` (replace) on stateful or addressable things: VNets, subnets with NICs, disks, storage
  accounts, public IPs.
- Any `destroy` the user didn't explicitly ask for.
- Changes to role assignments or identities (they belong in bootstrap).
- "Objects have changed outside of Terraform": drift. Explain it before planning over it.

## References

- [azurerm provider docs](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs) ·
  [azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm) ·
  [Terraform style guide](https://developer.hashicorp.com/terraform/language/style) ·
  [Azure Verified Modules](https://azure.github.io/Azure-Verified-Modules/) (study them; don't vendor them yet)
