#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# PreToolUse guard for Bash commands (wired in .claude/settings.json).
#
# Reads the hook JSON on stdin and answers with a permission decision:
#   deny : state-mutating or destructive infrastructure commands that must only
#          ever run through the gated CI pipeline (or by a human).
#   ask  : risky-but-legitimate commands; the human must approve each one.
#   (no output) : allowed; normal permission rules apply.
#
# This is a guardrail, not a sandbox: a determined bypass (eval, scripts,
# odd quoting) can slip past regexes. The real boundary is that Claude sessions
# hold NO Azure/Proxmox write credentials; applies run in GitHub Actions with
# an identity scoped to one resource group. See docs/ARCHITECTURE.md.
#
# Tests: tests/hooks/test-guard-commands.sh
# -----------------------------------------------------------------------------
set -euo pipefail

# Fail closed: if the guard can't inspect the command, block it (exit 2).
if ! command -v jq >/dev/null 2>&1; then
  echo "guard-commands: jq is not installed, so the safety hook cannot inspect commands. Install jq (apt-get install -y jq)." >&2
  exit 2
fi

input="$(cat)"

tool_name="$(jq -r '.tool_name // empty' <<<"$input")"
[[ "$tool_name" == "Bash" ]] || exit 0

cmd="$(jq -r '.tool_input.command // empty' <<<"$input")"
cwd="$(jq -r '.cwd // empty' <<<"$input")"
project_dir="${CLAUDE_PROJECT_DIR:-$(pwd)}"

# Collapse whitespace so "terraform    apply" can't dodge the patterns.
norm="$(tr -s '[:space:]' ' ' <<<"$cmd")"

decide() { # $1 = deny|ask, $2 = reason
  jq -cn --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: $d, permissionDecisionReason: $r}}'
  exit 0
}

matches() { grep -Eiq -- "$1" <<<"$norm"; }

# Command boundary: start of string, a shell separator, or a quote (ssh host 'cmd').
B="(^|[;&|(\`'\" ])"
TF="${B}(terraform|tofu)( -chdir=[^ ]+)?"

# --- Terraform / OpenTofu ----------------------------------------------------
in_labs=false
if [[ "$cwd" == "$project_dir/labs/"* ]] || matches '(^| |/)labs/'; then
  in_labs=true
fi

if matches "$TF (apply|destroy|import|taint|untaint|force-unlock)( |$)"; then
  if $in_labs; then
    decide ask "Terraform state change inside labs/ (local-only exercise). Confirm you want Claude to run it rather than typing it yourself."
  fi
  decide deny "Blocked: Terraform apply/destroy/import/taint/force-unlock never run from a Claude session. Open a PR; the terraform-lab workflow plans it, and apply runs via the gated 'azure-lab' environment. See CLAUDE.md -> Safety gates."
fi

if matches "$TF state (rm|mv|push|replace-provider)( |$)"; then
  decide deny "Blocked: direct state surgery (terraform state rm/mv/push). Explain the goal to the human; prefer moved/removed/import blocks in code, applied via the pipeline."
fi

if matches "$TF workspace delete( |$)"; then
  decide deny "Blocked: terraform workspace delete."
fi

# --- Secrets / state files read via the shell -------------------------------
if matches '\.tfstate(\.backup)?( |$|")' && ! matches "$TF "; then
  decide deny "Blocked: reading Terraform state files directly. They can contain secrets. Use 'terraform show' or 'terraform state show <addr>' if really needed."
fi

if matches "(^|[ /])\.env( |$|\")" && matches "${B}(cat|less|more|head|tail|grep|sed|awk|cp|scp|curl|base64|xxd|strings)( |$)"; then
  decide deny "Blocked: reading .env (secrets). Ask the human which variable names exist instead."
fi

# --- Git ---------------------------------------------------------------------
if matches "${B}git push( [^;&|]*)? (--force|-f)( |$)"; then
  decide deny "Blocked: git push --force. Use --force-with-lease on your own branch only, and never on main."
fi

if matches "${B}git push( [^;&|]*)? (origin )?(main|master)( |$)"; then
  decide ask "Direct push to main. The workflow is branch, then PR. Confirm this is intended."
fi

# --- Azure CLI -----------------------------------------------------------------
if matches "${B}az( [^;&|]*)? (delete|purge)( |$)"; then
  decide deny "Blocked: az delete/purge. Infrastructure is removed via code + pipeline (action: destroy)."
fi

if matches "${B}az( [^;&|]*)? (create|update|set|add|remove|assign|start|stop|restart|deallocate|import|deploy|invoke|reset|regenerate)( |$)"; then
  decide ask "Mutating az CLI command. Azure state should change via Terraform; confirm this one-off is intended."
fi

# --- Proxmox VE / Linux networking (Phase 5+) ----------------------------------
if matches "${B}(ifreload|ifup|ifdown)( |$)|systemctl (restart|reload|stop) networking"; then
  decide ask "Network reload on a host. Lockout risk! Require: backup of /etc/network/interfaces, a scheduled auto-revert (dead-man switch), and console access. See the proxmox skill."
fi

if matches "${B}qm (destroy|stop|shutdown|reset|reboot|migrate|remote-migrate|set|restore|rollback|delsnapshot|importdisk|importovf|disk)( |$)"; then
  decide ask "Proxmox qm command that changes VM state. Confirm after reviewing the impact summary."
fi

if matches "${B}pct (destroy|stop|shutdown|reboot|migrate|remote-migrate|set|restore|rollback|delsnapshot)( |$)"; then
  decide ask "Proxmox pct command that changes container state. Confirm after reviewing the impact summary."
fi

if matches "${B}pvesh (create|set|delete)( |$)"; then
  decide ask "Proxmox API write via pvesh. Confirm after reviewing the impact summary."
fi

# --- Ansible (Phase 3+) --------------------------------------------------------
if matches "${B}ansible-playbook( |$)" && ! matches '( --check| -C)( |$)'; then
  decide ask "ansible-playbook without --check. Run with --check --diff first and present the diff; confirm the real run."
fi

if matches "${B}ansible( [^;&|]*)? -m (shell|command|raw|reboot)( |$)"; then
  decide ask "Ad-hoc Ansible command with shell/command/raw/reboot. Confirm the target pattern and command."
fi

exit 0
