---
name: TOOL-NAME
description: WHAT this skill covers in one sentence. Use when the user mentions TRIGGER1, TRIGGER2, TRIGGER3, or works under infra/TOOL/.
---

# TOOL DISPLAY NAME

One paragraph: what this tool does in *this* lab and how it fits the pipeline
(NetBox/facts → Terraform → Ansible → reconcile).

## Layout

Where code for this tool lives (`infra/TOOL/...`) and the file conventions.

## Read-only pre-flight (always first)

Commands or queries that inspect current state without changing anything:

```bash
# e.g. TOOL status / list / show
```

## Write gates

| Operation | Gate |
|---|---|
| EXAMPLE: apply/run | dry-run (`--check --diff` / `plan`) → impact summary → human approval |
| EXAMPLE: destroy/delete | human-only, never from a session |

## Validate

```bash
# linter / validator / tests that CI also runs
```

## Lab-specific pitfalls

- Constraints of running this on Azure / nested virtualization / this network plan.

## References

- Official documentation links only.
