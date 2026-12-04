# Runbook: bootstrap Azure (one-off, human-run)

Everything here happens in a **browser**: Azure Cloud Shell plus GitHub. No local computer is
needed. After this runbook, all Azure changes go through the GitHub Actions pipeline.

> Claude never runs these steps. They need your Owner rights, and they create the identities that
> everything else trusts. Claude can explain any step; ask it to.

## 0. Prerequisites

- An Azure subscription where you're **Owner** (needed to create role assignments).
- Permission to create Entra ID app registrations (default for members of your own tenant).
- Owner/admin on the GitHub repo `Silverx008/IAC`.

## 1. Open Cloud Shell

Go to <https://shell.azure.com> and choose **Bash**. Cloud Shell is already logged in as you and ships
with `terraform`, `az`, `git` and `ansible`.

```bash
terraform version          # need >= 1.9
az account list -o table   # find your subscription
az account set --subscription "<SUBSCRIPTION_ID>"
```

## 2. Register resource providers (once per subscription)

The pipeline identity is scoped to one resource group, so it can't do this itself.

```bash
for rp in Microsoft.Storage Microsoft.Network Microsoft.Compute Microsoft.Consumption Microsoft.ManagedIdentity; do
  az provider register --namespace "$rp"
done
az provider list --query "[?registrationState=='Registered'].namespace" -o tsv | sort
```

## 3. Configure bootstrap

```bash
git clone https://github.com/Silverx008/IAC.git && cd IAC/infra/terraform/bootstrap
cp terraform.tfvars.example terraform.tfvars
code terraform.tfvars      # set subscription_id, budget_contact_emails; check location/prefix
```

`location` and `prefix` must match `lab/facts.yaml`.

## 4. Plan, review, apply

```bash
terraform init
terraform plan -out=bootstrap.tfplan
```

**Read the plan.** You should see 19 resources to add and **0** to change or destroy: two
resource groups, a storage account and container, two Entra apps with service principals, three
federated credentials, five role assignments, a budget and a random suffix. If anything else
appears, stop and ask why.

```bash
terraform apply bootstrap.tfplan
```

## 5. Move bootstrap state into the backend it just created

```bash
terraform output -raw backend_hcl_bootstrap > backend.hcl
cat > backend.tf <<'EOF'
terraform {
  backend "azurerm" {}
}
EOF
terraform init -backend-config=backend.hcl -migrate-state   # answer "yes"
```

If you get `403 AuthorizationPermissionMismatch`, the new *Storage Blob Data Contributor* role
hasn't propagated yet. Wait 2–5 minutes and retry. Once migration succeeds:

```bash
rm -f terraform.tfstate terraform.tfstate.backup bootstrap.tfplan
terraform plan     # must say: No changes.
```

Commit `backend.tf` (it holds no values) through a PR, or ask Claude to add it.

## 6. Configure GitHub

**a) Repository variables** (not secrets; none of these values grant access by themselves):

```bash
terraform output -raw github_variables_commands
```

Run the printed `gh variable set …` lines in Cloud Shell (`gh auth login` first). Or enter them
by hand under *GitHub → Settings → Secrets and variables → Actions → Variables*.

**b) The `azure-lab` environment**, under *GitHub → Settings → Environments → New environment →
`azure-lab`*:

- **Required reviewers:** add yourself. Every apply or destroy then waits for your click.
- **Deployment branches:** *Selected branches* → `main` only.

> Required reviewers on **private** repos need a paid GitHub plan. On GitHub Free with a private
> repo, the gate is weaker: apply runs only through manual `workflow_dispatch` on `main`, which only
> you can trigger. That's acceptable for a solo lab, but know the difference.

## 7. First pipeline run

1. Create a branch, make a trivial edit under `infra/terraform/environments/lab/`, and open a PR.
2. The **terraform-lab** workflow posts a plan comment. Expect 10 resources to add: a VNet, 3 subnets,
   3 NSGs and 3 subnet–NSG associations.
3. Merge. Go to *Actions → terraform-lab → Run workflow*, pick `apply`, and approve the environment.
4. Check the portal: `rg-iaclab-lab` now contains `vnet-iaclab-lab`.

## Teardown

- **Lab resources:** run the workflow with `action: destroy`. Do this whenever you pause the lab;
  later phases add VMs that cost money by the hour.
- **Bootstrap (everything):** in Cloud Shell, move state back to local first, then destroy:

  ```bash
  cd IAC/infra/terraform/bootstrap
  rm backend.tf && terraform init -migrate-state      # copies state back to local
  terraform destroy
  ```
