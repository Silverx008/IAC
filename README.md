# IaC Learning Harness

A hands-on, **computer-independent** lab for learning Infrastructure as Code on Microsoft Azure,
with Claude Code as a tutor and pair engineer.

**Tool path:** Terraform → Azure → Ansible → NetBox (Source of Truth) → Proxmox VE (nested on Azure)
→ the integrated pipeline → whatever you add next.

```
You (browser / phone)
 ├─ Claude Code on the web ── writes code, lints, explains, quizzes ── no cloud credentials
 ├─ GitHub ── PRs, CI checks, plan comments, you approve applies
 └─ Azure Cloud Shell ── one-off bootstrap only
                     │
GitHub Actions (OIDC, no secrets) ──► Azure: rg-iaclab-lab   (state in rg-iaclab-tfstate)
```

## Start here

| Step | What | Where |
|---|---|---|
| 1 | Read the roadmap and tick what you already know | [docs/LEARNING-ROADMAP.md](docs/LEARNING-ROADMAP.md) |
| 2 | Understand where things run and why | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| 3 | **Lab 01:** Terraform fundamentals, local only, free | [labs/01-terraform-fundamentals](labs/01-terraform-fundamentals/README.md) |
| 4 | **Lab 02:** bootstrap Azure, first pipeline apply | [labs/02-azure-bootstrap](labs/02-azure-bootstrap/README.md) → [runbook](docs/RUNBOOK-bootstrap.md) |

Open a Claude Code session on this repo (claude.ai/code, environment **iac**) and try:

- *"Where am I on the roadmap and what should I do next?"*
- *"Walk me through Lab 01 step by step. Make me predict each result first."*
- *"Explain the bootstrap main.tf like I'm new to Azure RBAC."*
- *"Quiz me on Terraform state."*
- *"Add Ansible to the harness."* (Phase 3, via the `harness-extender` skill)

## Repository layout

```
CLAUDE.md                     agent constitution: routing table, safety gates (< 150 lines)
.claude/
  settings.json               permissions + PreToolUse safety hook
  hooks/guard-commands.sh     blocks apply/destroy/state edits; asks on risky commands
  skills/
    iac-tutor/                learning mode: predict-then-run, hints, quizzes
    terraform-azure/          conventions, gates, plan review for infra/terraform
    harness-extender/         SOP + template for onboarding the next tool
docs/                         architecture, roadmap, runbook, decision records
lab/facts.yaml                interim Source of Truth (names, CIDRs, VLANs)
labs/                         hands-on exercises with "check yourself" lists
infra/terraform/
  bootstrap/                  state backend, OIDC identities, budget (human-run once)
  environments/lab/           the stack the pipeline applies
  modules/azure-lab-network/  VNet + subnets + NSGs from facts
scripts/verify-harness.sh     harness health check
tests/hooks/                  tests for the safety hook
.github/workflows/            ci (static checks) · terraform-lab (plan/apply via OIDC)
```

## Safety model in one paragraph

Claude sessions have **no Azure credentials**. Every change becomes a PR, CI posts a plan made
with a **read-only** identity, and an apply happens only when *you* trigger it and approve the
`azure-lab` environment. Even then, the apply identity can only touch one resource group. A
PreToolUse hook additionally blocks `terraform apply`/`destroy`, state surgery, `az … delete`,
and asks before network reloads or non-check Ansible runs. Details:
[ARCHITECTURE §2](docs/ARCHITECTURE.md#2-trust-boundaries-defense-in-depth).

## Checks

```bash
scripts/verify-harness.sh       # tools, skills, routing, hook tests, gitignore coverage
terraform fmt -check -recursive
tflint --recursive
```
