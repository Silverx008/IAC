#!/usr/bin/env bash
# Table-driven tests for .claude/hooks/guard-commands.sh.
# Usage: tests/hooks/test-guard-commands.sh     (exit 0 = all pass)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
hook="$root/.claude/hooks/guard-commands.sh"
export CLAUDE_PROJECT_DIR="$root"

pass=0
fail=0

# expect <deny|ask|allow> <command> [cwd]
expect() {
  local want="$1" cmd="$2" cwd="${3:-$root}" out got
  out="$(jq -cn --arg c "$cmd" --arg d "$cwd" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' | "$hook")"
  got="$(jq -r '.hookSpecificOutput.permissionDecision // "allow"' <<<"${out:-{\}}")"
  if [[ "$got" == "$want" ]]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL  want=%-5s got=%-5s  %s  (cwd=%s)\n' "$want" "$got" "$cmd" "$cwd"
  fi
}

# --- Terraform ---
expect deny  "terraform apply"
expect deny  "terraform apply -auto-approve"
expect deny  "terraform   apply   tfplan"
expect deny  "cd infra/terraform/environments/lab && terraform apply"
expect deny  "terraform -chdir=infra/terraform/environments/lab destroy"
expect deny  "tofu destroy -auto-approve"
expect deny  "terraform import azurerm_resource_group.x /subscriptions/x"
expect deny  "terraform force-unlock 1234"
expect deny  "terraform state rm module.network"
expect deny  "terraform state mv a b"
expect deny  "terraform workspace delete dev"
expect ask   "terraform apply" "$root/labs/01-terraform-fundamentals/starter"
expect ask   "cd labs/01-terraform-fundamentals/starter && terraform apply -auto-approve"
expect allow "terraform plan -out=tfplan"
expect allow "terraform init -backend=false"
expect allow "terraform validate"
expect allow "terraform fmt -check -recursive"
expect allow "terraform state list"
expect allow "terraform state show random_pet.lab_name"
expect allow "terraform show tfplan"
expect allow "grep -rn 'apply' docs/"

# --- Secrets ---
expect deny  "cat terraform.tfstate"
expect deny  "head -50 infra/terraform/bootstrap/terraform.tfstate.backup"
expect deny  "cat .env"
expect deny  "grep TOKEN .env"
expect allow "cp .env.example .env.sample-check"
expect allow "ls -la"

# --- Git ---
expect deny  "git push --force origin feature"
expect deny  "git push -f"
expect ask   "git push origin main"
expect allow "git push -u origin claude/phase-1"
expect allow "git push --force-with-lease origin claude/phase-1"
expect allow "git status"

# --- Azure CLI ---
expect deny  "az group delete -n rg-iaclab-lab --yes"
expect deny  "az keyvault purge -n kv"
expect ask   "az vm start -g rg -n vm"
expect ask   "az network nsg rule create -g rg --nsg-name n -n r"
expect ask   "az role assignment create --assignee x --role Reader"
expect allow "az vm list -o table"
expect allow "az account show"
expect allow "az network vnet show -g rg -n vnet"

# --- Proxmox / networking ---
expect ask   "ifreload -a"
expect ask   "ssh root@pve1 'ifreload -a'"
expect ask   "systemctl restart networking"
expect ask   "qm destroy 100"
expect ask   "qm remote-migrate 100 100 'host=x' --target-bridge vmbr0 --target-storage local-lvm"
expect ask   "qm set 100 --net0 virtio,bridge=vmbr1,tag=10"
expect ask   "pct destroy 200"
expect ask   "pvesh create /nodes/pve1/qemu"
expect allow "qm list"
expect allow "qm config 100"
expect allow "bridge -compressvlans vlan show"
expect allow "pvesh get /cluster/resources"

# --- Ansible ---
expect ask   "ansible-playbook site.yml"
expect ask   "ansible all -m shell -a 'reboot'"
expect allow "ansible-playbook site.yml --check --diff"
expect allow "ansible-playbook -C site.yml"
expect allow "ansible all -m ping"
expect allow "ansible-lint"

# --- Non-Bash tools are ignored ---
out="$(jq -cn '{tool_name: "Read", tool_input: {file_path: "x"}}' | "$hook")"
if [[ -z "$out" ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL  non-Bash tool produced output"; fi

echo "guard-commands: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
