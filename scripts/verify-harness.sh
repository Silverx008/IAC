#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Harness health check.
#   scripts/verify-harness.sh        full check (tools + structure)
#   scripts/verify-harness.sh --ci   structure only (CI installs its own tools)
#
# Checks: required CLIs per phase, skill frontmatter, CLAUDE.md size and
# routing, hook wiring and tests, and git-ignore coverage for secrets.
# -----------------------------------------------------------------------------
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

ci=false
[[ "${1:-}" == "--ci" ]] && ci=true

errors=0
warnings=0
ok()   { printf '  \033[32mok\033[0m    %s\n' "$1"; }
warn() { printf '  \033[33mwarn\033[0m  %s\n' "$1"; warnings=$((warnings + 1)); }
err()  { printf '  \033[31mFAIL\033[0m  %s\n' "$1"; errors=$((errors + 1)); }

# --- 1. Tools ------------------------------------------------------------------
# name | phase it becomes required | install hint
TOOLS=(
  "git|1|preinstalled almost everywhere"
  "jq|1|apt-get install -y jq (the safety hook needs it)"
  "terraform|1|https://developer.hashicorp.com/terraform/install"
  "tflint|1|https://github.com/terraform-linters/tflint#installation"
  "shellcheck|1|apt-get install -y shellcheck  or  pip install shellcheck-py"
  "az|2|preinstalled in Azure Cloud Shell; optional in Claude sessions"
  "ansible|3|pip install ansible-core"
  "ansible-lint|3|pip install ansible-lint"
)
current_phase="${HARNESS_PHASE:-1}"

if ! $ci; then
  echo "Tools (phase ${current_phase}; override with HARNESS_PHASE=N)"
  for entry in "${TOOLS[@]}"; do
    IFS='|' read -r name phase hint <<<"$entry"
    if command -v "$name" >/dev/null 2>&1; then
      ok "$name"
    elif (( phase <= current_phase )); then
      err "$name missing: $hint"
    else
      echo "  -     $name (needed from phase $phase)"
    fi
  done
fi

# --- 2. Skills -----------------------------------------------------------------
echo "Skills"
for skill_md in .claude/skills/*/SKILL.md; do
  dir="$(basename "$(dirname "$skill_md")")"
  before=$errors
  if [[ "$(head -1 "$skill_md")" != "---" ]]; then
    err "$skill_md: missing YAML frontmatter"
    continue
  fi
  front="$(awk 'NR==1{next} /^---$/{exit} {print}' "$skill_md")"
  name="$(sed -n 's/^name:[[:space:]]*//p' <<<"$front" | head -1)"
  desc="$(sed -n 's/^description:[[:space:]]*//p' <<<"$front" | head -1)"

  if [[ -z "$name" ]]; then err "$dir: frontmatter has no name"; continue; fi
  [[ "$name" == "$dir" ]] || err "$dir: name '$name' must equal directory name"
  [[ "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ && ${#name} -le 64 ]] || err "$dir: name must be kebab-case, <= 64 chars"
  if [[ -z "$desc" ]]; then
    err "$dir: frontmatter has no description"
  elif (( ${#desc} > 1024 )); then
    err "$dir: description longer than 1024 chars"
  fi
  grep -q "\.claude/skills/$dir/" CLAUDE.md || err "$dir: not listed in the CLAUDE.md routing table"
  lines=$(wc -l <"$skill_md")
  (( lines <= 250 )) || warn "$dir: SKILL.md is $lines lines; move detail into references/"
  if (( errors == before )); then ok "$dir"; fi
done

# --- 3. CLAUDE.md ---------------------------------------------------------------
echo "CLAUDE.md"
if [[ -f CLAUDE.md ]]; then
  lines=$(wc -l <CLAUDE.md)
  if (( lines < 150 )); then ok "$lines lines (< 150)"; else err "$lines lines; must stay < 150 (progressive disclosure)"; fi
  # every active route must point at an existing skill
  while read -r path; do
    [[ -f "$path/SKILL.md" ]] || err "routing table points at missing $path/SKILL.md"
  done < <(grep -oE '\.claude/skills/[a-z0-9-]+' CLAUDE.md | sort -u)
else
  err "CLAUDE.md missing"
fi

# --- 4. Hooks --------------------------------------------------------------------
echo "Hooks"
hook=.claude/hooks/guard-commands.sh
if [[ -x "$hook" ]]; then ok "$hook executable"; else err "$hook missing or not executable"; fi
if jq -e '.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[] | select(.command | contains("guard-commands.sh"))' .claude/settings.json >/dev/null 2>&1; then
  ok "guard wired in .claude/settings.json"
else
  err "guard-commands.sh not wired as a PreToolUse Bash hook in .claude/settings.json"
fi
if tests/hooks/test-guard-commands.sh >/tmp/verify-hook-tests.$$ 2>&1; then
  ok "$(tail -1 /tmp/verify-hook-tests.$$)"
else
  err "hook tests failed:"; sed 's/^/        /' /tmp/verify-hook-tests.$$
fi
rm -f /tmp/verify-hook-tests.$$

# --- 5. Secret hygiene -------------------------------------------------------------
echo "Secret hygiene"
for pattern in .env terraform.tfstate x.tfvars .terraform/x .mcp.json backend.hcl tfplan; do
  if git check-ignore -q --no-index "$pattern" 2>/dev/null; then ok "ignored: $pattern"; else err "not git-ignored: $pattern"; fi
done
if git ls-files 2>/dev/null | grep -E '\.tfstate|(^|/)\.env$|\.tfvars$' ; then
  err "tracked files above look like state/secrets"
fi

# --- Summary -------------------------------------------------------------------------
echo
if (( errors > 0 )); then
  echo "verify-harness: $errors error(s), $warnings warning(s)"
  exit 1
fi
echo "verify-harness: all good ($warnings warning(s))"
