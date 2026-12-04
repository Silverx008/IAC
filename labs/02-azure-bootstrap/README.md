# Lab 02: Azure bootstrap and your first pipeline apply

**Goal:** create the remote state backend, a least-privilege CI identity (GitHub OIDC, no secrets)
and a budget alert, then deploy the lab network **through the pipeline**, not by hand.
**Time:** 2–4 h. **Cost:** a few cents per month (state storage); VNets and NSGs are free.
**Needs:** an Azure subscription where you're Owner, and a browser.

Follow **[docs/RUNBOOK-bootstrap.md](../../docs/RUNBOOK-bootstrap.md)** step by step. This page
holds the learning questions to answer as you go.

## Before you start: read and predict

1. Read `infra/terraform/bootstrap/main.tf` end to end. List every resource it will create. Which
   ones cost money?
2. Why are there **two** CI identities (`plan` and `apply`)? What could go wrong if the PR-plan job
   had Contributor rights? (Think: a malicious pull request from a fork.)
3. Why is `shared_access_key_enabled = false` on the state storage account? What does Terraform use
   instead?
4. Why does bootstrap start with **local** state, and why do we migrate it afterwards?

## During

5. After `terraform apply` in Cloud Shell, open the Azure portal and find the federated credentials
   under *Entra ID → App registrations → gh-iaclab-apply → Certificates & secrets → Federated
   credentials*. Read the subject string. Which exact GitHub job may use this identity?
6. After the state migration, open the storage container in the portal. Find `bootstrap.tfstate`.
   Open *Versions*. Why does versioning matter for state?

## The pipeline

7. Open a PR that changes nothing but a comment in `infra/terraform/environments/lab/main.tf`.
   Watch the `terraform-lab` workflow post a plan to the PR.
8. Merge, then run the workflow manually with `action: apply`. Approve the `azure-lab` environment
   deployment. Watch the VNet appear.
9. Add a subnet in `lab/facts.yaml` (e.g. `bastion: { prefix: 10.42.2.0/24 }`) via a PR. Read the
   plan comment. Merge and apply. You've just made an infrastructure change without
   any credentials on any computer.

## Check yourself

- [ ] I can explain OIDC workload identity federation in two sentences.
- [ ] I can explain why the apply identity can't touch anything outside `rg-iaclab-lab`.
- [ ] I know where state lives, how it's locked, and how I'd recover a previous version.
- [ ] I received a budget alert test or at least confirmed the budget exists in *Cost Management*.

**References:** [azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm) ·
[GitHub OIDC with Azure](https://docs.github.com/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-azure) ·
[Workload identity federation](https://learn.microsoft.com/entra/workload-id/workload-identity-federation) ·
[Azure RBAC](https://learn.microsoft.com/azure/role-based-access-control/overview)
