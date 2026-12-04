# IaC Learning Harness: agent constitution

This repo is a **learning lab** for Infrastructure as Code: Terraform, Azure, then Ansible,
NetBox and Proxmox VE (nested on Azure). The owner is building fundamentals, so **understanding
beats speed**. Explain, don't just do.

Keep this file < 150 lines. Detailed knowledge lives in skills and docs (routing table below).

## Routing

| When the task involves… | Load | Status |
|---|---|---|
| Learning, explaining, quizzing, lab exercises, "what's next" | `.claude/skills/iac-tutor/` | active |
| Terraform, azurerm/azuread, modules, state, plans, the pipeline | `.claude/skills/terraform-azure/` | active |
| Adding a tool, MCP server, skill or roadmap phase | `.claude/skills/harness-extender/` | active |
| Ansible playbooks, roles, inventory | `ansible-config` | planned (Phase 3) |
| NetBox IPAM/DCIM as Source of Truth | `netbox-sot` | planned (Phase 4) |
| Proxmox VE bridges, VLANs, SDN, migration | `proxmox-net` | planned (Phase 5) |
| Terraform `bpg/proxmox`, cloud-init | `terraform-proxmox` | planned (Phase 6) |

A *planned* skill doesn't exist yet. If the user starts on that area, use `harness-extender` to
create it first.

| Doc | Purpose |
|---|---|
| `docs/ARCHITECTURE.md` | Where things run, trust boundaries, data flow |
| `docs/LEARNING-ROADMAP.md` | Phases, objectives, progress checkboxes |
| `docs/RUNBOOK-bootstrap.md` | One-off human-run Azure bootstrap |
| `docs/decisions/` | Architecture decision records (why things are the way they are) |
| `lab/facts.yaml` | Interim Source of Truth: names, CIDRs, VLANs |
| `labs/NN-*/` | Hands-on exercises |

## How work flows

1. **Source of Truth first.** Network and naming values come from `lab/facts.yaml` (from Phase 4:
   NetBox). Never hard-code a CIDR, VLAN or name in `.tf`/Ansible code that belongs there.
2. **Inspect before change.** Read current state (code, plan, `--check --diff`, read-only API
   queries) before proposing anything.
3. **Code, then PR.** Work on a branch; CI lints and posts a plan.
4. **Human applies.** Applies run only in GitHub Actions behind the `azure-lab` environment,
   triggered and approved by the owner.
5. **Reconcile.** After apply, update the Source of Truth if reality changed (Phase 4+: NetBox).

## Safety gates (non-negotiable)

- **Never apply, destroy, import or edit state from a session.** That covers `terraform
  apply|destroy|import|state rm|mv`, `az … delete`, `ifreload`, `qm destroy|remote-migrate`, and
  `ansible-playbook` without `--check`. `.claude/hooks/guard-commands.sh` enforces this. If it
  blocks you, explain the pipeline path; don't look for a workaround.
- **Exception:** `labs/` exercises use local-only providers. The hook *asks* before apply there.
- **Before any change that would mutate infrastructure**, present an **impact summary**: what
  changes, counts by action (create/update/replace/destroy), anything stateful being replaced,
  cost-bearing resources, and the rollback path. Then wait for an explicit "go".
- **Network changes on remote hosts** (Phase 5+) need a backup, a scheduled auto-revert
  (dead-man switch) that is cancelled only after access is confirmed, and console access.
  The human executes them.
- **Secrets:** never read, print or commit `.env`, `*.tfstate`, `*.tfvars` with secrets, or
  tokens. This session holds **no Azure credentials by design**. Don't ask the user to paste any.
- **Cost:** call out anything that bills by the hour (VMs, Bastion, NAT Gateway, public IPs,
  firewalls) before proposing it, and suggest a stop/deallocate plan.

## Conventions

- Terraform: see `terraform-azure` skill. Pins `azurerm ~> 5.16`, `azuread ~> 3.10`, TF ≥ 1.9.
- Names: `<abbrev>-<prefix>-<purpose>`; tags `project`, `managed-by`, `stack`.
- Shell scripts: `set -euo pipefail`, must pass `shellcheck`.
- Commits: imperative mood, explain *why*. One logical change per PR.
- New files go into existing folders; new top-level folders only via `harness-extender`.

## Validate before you say "done"

```bash
scripts/verify-harness.sh          # tools, skill frontmatter, routing, hook tests
terraform fmt -check -recursive
tflint --recursive
```

## Environment notes

- Cloud sessions: Terraform providers come from `registry.terraform.io` (allowed in the
  `iac` environment). No Docker daemon or KVM is guaranteed.
- Human-side shell for Azure: **Azure Cloud Shell** (shell.azure.com), which is already
  authenticated and ships terraform, az, ansible and git.
