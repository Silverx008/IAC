---
name: harness-extender
description: Standard procedure for adding a new tool, provider, MCP server, skill or roadmap phase to this IaC harness. Use when the user says "add <tool> to the harness", "onboard <tool>", "start phase N", "create a skill for X", "add an MCP server for X" (e.g. Ansible, NetBox, Proxmox, Packer, Vault, Kubernetes/Talos, Cloudflare, Prometheus).
---

# Harness Extender

The harness grows one tool at a time, and every addition follows the same steps. The goal is
that `CLAUDE.md` stays small, each tool's knowledge lives in its own skill, and `verify-harness.sh`
proves the result is consistent.

## Step 0: Is it time?

Check `docs/LEARNING-ROADMAP.md`. If the tool belongs to a later phase whose prerequisites
aren't ticked, say so and suggest finishing the current phase first. The user may override this;
it's their call.

## Step 1: Research (read-only)

- Official docs, current stable version, install method that works in **Azure Cloud Shell and
  a Linux CI runner** (no local-only tooling).
- Its linter/validator (e.g. `ansible-lint`, `packer validate`, `kubeconform`).
- **MCP server?** Only add one if it passes all of these:
  1. Official (vendor-maintained) or clearly maintained (commits in the last ~3 months, real users).
  2. Offers a **read-only mode** or tool filtering; writes are optional and off by default.
  3. Small tool surface. Every tool schema costs context in every session, so prefer servers that
     let you enable a subset.
  4. Runs headless via `uvx`, `npx` or a static binary (Docker isn't guaranteed in cloud sessions).

  If none qualifies, use the CLI or REST API from the skill instead. That's a perfectly good answer.

Present findings and a proposed change list to the user **before** writing files.

## Step 2: Scaffold the skill

Copy `templates/SKILL.template.md` to `.claude/skills/<tool-name>/SKILL.md` (kebab-case,
≤ 64 chars, must equal the `name:` field). Fill in every section; delete none:

- `description`: what it covers plus **trigger words** users will actually type.
- Read-only pre-flight checks (what to inspect before proposing any change).
- Write gates: which operations need plan/check/diff first, and which are human-only.
- Validation commands (lint, validate, test).
- Pitfalls specific to *this* lab (Azure networking constraints, nested virtualization, etc.).
- References: official docs only.

Keep it under ~200 lines. Long command catalogues go in `.claude/skills/<tool-name>/references/*.md`
and are linked from SKILL.md (they load only when needed).

## Step 3: Wire it in

1. **Routing:** add a row to the table in `CLAUDE.md` and change its status from *planned*
   to *active*. Keep `CLAUDE.md` under 150 lines.
2. **Safety:** if the tool can mutate infrastructure, add deny/ask patterns to
   `.claude/hooks/guard-commands.sh` **and** matching cases to `tests/hooks/test-guard-commands.sh`.
   Run the tests.
3. **Verification:** add the CLI to the `TOOLS` table in `scripts/verify-harness.sh` with its phase.
4. **CI:** add a lint/validate job (or step) in `.github/workflows/ci.yml`.
5. **MCP (only if Step 1 approved one):** add an entry to `.mcp.json.example`. Credentials come
   from environment variables, never inline values, and the read-only mode is on by default.
6. **Code location:** `infra/<tool>/` (e.g. `infra/ansible/`, `infra/packer/`).
7. **Learning:** add a `labs/NN-<tool>/README.md` in the existing lab format (goal, cost,
   predict-then-run steps, "check yourself" boxes) and link it from the roadmap.
8. **Decision record:** if the choice was non-obvious (tool A vs B, MCP vs CLI), add
   `docs/decisions/NNNN-<title>.md`.

## Step 4: Prove it

```bash
scripts/verify-harness.sh
tests/hooks/test-guard-commands.sh
```

Both must pass. Then commit on a branch and open a PR (when the user asks) with a summary of
what was added and why.

## Planned skills (from the roadmap)

| Skill | Phase | Notes |
|---|---|---|
| `ansible-config` | 3 | `azure.azcollection` inventory first; `community.proxmox` and `netbox.netbox` later |
| `netbox-sot` | 4 | netbox-docker on a VM; MCP candidate: `netboxlabs/netbox-mcp-server` (read-only) |
| `proxmox-net` | 5 | nested PVE on Azure; L2 lives only inside the host; dead-man-switch network changes |
| `terraform-proxmox` | 6 | `bpg/proxmox` provider, cloud-init templates |
