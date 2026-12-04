# ADR 0001: Tooling, hosting and safety model

- **Status:** accepted
- **Date:** 2026-12-04

## Context

The repo is a learning harness for IaC: Terraform, Azure, Ansible, NetBox and Proxmox VE. It must
be usable **without the owner's personal computer**, there is no existing infrastructure, and the
target platform is Microsoft Azure. An AI agent (Claude Code) helps author and teach, and must not
be able to damage infrastructure.

## Decisions

1. **GitHub repo + Claude Code on the web** is the working environment. Nothing depends on a
   local machine.
2. **Terraform** (not OpenTofu) is the default CLI. Reasons: Azure docs, Microsoft Learn and the
   Terraform Associate certification all use it. The code avoids Terraform-only features, so
   switching to OpenTofu later is a one-line change in CI.
3. **Azure is the lab substrate.** Proxmox VE runs *nested* on Azure VMs and NetBox runs on an
   Azure VM. That accepts the L2 limitations of Azure VNets (see ARCHITECTURE §4) in exchange for
   no hardware and pay-per-use cost.
4. **Remote state** lives in Azure Storage with Entra ID auth only (shared keys disabled),
   versioning and soft delete.
5. **GitHub Actions with OIDC** is the only automated writer to Azure. There are two identities:
   `plan` (Reader on the lab RG) and `apply` (Contributor on the lab RG, usable only from the
   `azure-lab` environment). No client secrets exist anywhere.
6. **Claude sessions hold no cloud credentials.** They author, lint, validate and explain.
   The PreToolUse hook adds a second layer against mistakes.
7. **Bootstrap is human-run in Azure Cloud Shell** (browser-based, already authenticated).
8. **Phased growth.** Tools are added one roadmap phase at a time through the `harness-extender`
   skill. MCP servers are added only when they pass the vetting criteria in that skill. In Phase 1
   the only candidate is the HashiCorp Terraform MCP server, and it's optional.

## Consequences

- No `terraform plan` against Azure inside a Claude session. Plans appear as PR comments instead.
  This is slower, but it's the same workflow teams use in production.
- Required reviewers on the `azure-lab` environment need a paid GitHub plan for private repos;
  on GitHub Free the gate is "manual dispatch on main".
- Nested Proxmox on Azure can't demonstrate physical-switch trunking. VLAN-aware bridges,
  routing guests and VXLAN/EVPN cover the concepts.

## Alternatives considered

- **Local laptop + home lab:** rejected because it isn't computer-independent.
- **Service principal with a client secret in a cloud-session env var:** rejected. The secret
  would be long-lived and stored in plain text.
- **Every MCP server from the original prompt (six of them):** rejected for now because of context
  cost and immature write gates. Revisit per phase.
