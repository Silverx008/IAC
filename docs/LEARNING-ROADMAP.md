# Learning roadmap

Tick boxes as you go (`- [x]`). Claude's `iac-tutor` skill reads this file to see where you are.
Each phase ends with something **running** and a "check yourself" list in its lab.

Estimated pace at ~5 h/week: Phases 0–2 ≈ 4–6 weeks, the whole path ≈ 5–7 months.

---

## Phase 0: Foundations (no cloud cost)

Concepts every later phase assumes. Do these in parallel with Phase 1.

- [ ] **Git & GitHub:** branch, commit, PR, merge, rebase basics. *Ref:* [Pro Git ch. 1–3](https://git-scm.com/book/en/v2)
- [ ] **Linux shell:** navigation, permissions, pipes, `ssh`, `systemctl`, `journalctl`, editing in `vim`/`nano`
- [ ] **Data formats:** YAML (indentation, lists vs maps, anchors), JSON, HCL basics
- [ ] **IP networking:** subnetting/CIDR by hand (`/24`, `/26`, `/16`), gateway, DNS, NAT, routing table
- [ ] **Layer 2:** MAC, switching, broadcast domains, **VLANs & 802.1Q**, access vs trunk ports, native VLAN
- [ ] **Azure fundamentals:** tenant / subscription / resource group, Entra ID, RBAC, regions, VNets, NSGs, Cost Management. *Ref:* [AZ-900 learning path](https://learn.microsoft.com/training/courses/az-900t00)
- [ ] **IaC concepts:** declarative vs imperative, idempotency, drift, immutable vs mutable infra, GitOps

## Phase 1: Terraform fundamentals + harness ← *you are here*

- [ ] Read `CLAUDE.md`, `docs/ARCHITECTURE.md`; ask Claude to explain any part you can't
- [ ] **Lab 01**: [labs/01-terraform-fundamentals](../labs/01-terraform-fundamentals/README.md) (local only)
- [ ] Explain: providers, resources, data sources, variables, outputs, locals, state, lock file
- [ ] Explain: `for_each` vs `count`, `depends_on`, lifecycle meta-arguments
- [ ] Read `.claude/hooks/guard-commands.sh` and its tests. Add one test case of your own.
- [ ] *Ref:* [Terraform tutorials: Azure](https://developer.hashicorp.com/terraform/tutorials/azure-get-started)

## Phase 2: Azure + Terraform for real

- [ ] **Lab 02**: [labs/02-azure-bootstrap](../labs/02-azure-bootstrap/README.md): state backend, OIDC, budget
- [ ] First pipeline apply: lab VNet through PR → plan → approve → apply
- [ ] Write a module yourself: `modules/azure-linux-vm` (Ubuntu, SSH key only, no public IP, auto-shutdown)
- [ ] Deploy a jump host into `snet-mgmt`; reach it via Tailscale or a temporary NSG rule
- [ ] Break something on purpose: change a resource in the portal, then detect and explain the drift
- [ ] *Optional cert:* [Terraform Associate (004)](https://developer.hashicorp.com/certifications/infrastructure-automation)

## Phase 3: Ansible (configuration management)

- [ ] Concepts: inventory, modules, tasks, handlers, roles, variables precedence, idempotency, `--check --diff`
- [ ] Dynamic inventory with `azure.azcollection.azure_rm` (tags → groups)
- [ ] Role: baseline hardening (users, SSH, unattended upgrades, firewall) applied to the jump host
- [ ] `ansible-lint` in CI; Molecule test for one role
- [ ] Create the `ansible-config` skill with `harness-extender`
- [ ] *Ref:* [Ansible docs](https://docs.ansible.com/ansible/latest/getting_started/index.html) · [azure.azcollection](https://docs.ansible.com/ansible/latest/collections/azure/azcollection/)

## Phase 4: NetBox as Source of Truth

- [ ] Deploy NetBox (`netbox-community/netbox-docker`) on a VM in `snet-services` with Terraform + Ansible
- [ ] Model the lab: site, prefixes (`10.42.0.0/16`, `10.50.x.0/24`), VLAN group + VLANs, Azure VMs as virtual machines
- [ ] Seed NetBox from `lab/facts.yaml` (Ansible `netbox.netbox` collection), then flip direction: Terraform reads NetBox
- [ ] Ansible dynamic inventory from NetBox (`netbox.netbox.nb_inventory`)
- [ ] Read-only NetBox MCP server (`netboxlabs/netbox-mcp-server`) via `harness-extender`
- [ ] *Ref:* [NetBox docs](https://netboxlabs.com/docs/netbox/) · [netbox.netbox collection](https://docs.ansible.com/ansible/latest/collections/netbox/netbox/)

## Phase 5: Proxmox VE (nested on Azure)

- [ ] Deploy a nested-virt-capable VM; install PVE on Debian per the [official guide](https://pve.proxmox.com/wiki/Install_Proxmox_VE_on_Debian_12_Bookworm)
- [ ] Networking: `vmbr0` (host), `vmbr1` VLAN-aware (`bridge-vlan-aware yes`, `bridge-vids 2-4094`), guest `tag=<vid>` vs guest-side trunk
- [ ] Practise the **dead-man switch**: scheduled auto-revert of `/etc/network/interfaces`, cancelled only after you confirm access
- [ ] Router-on-a-stick: OPNsense or VyOS guest routing VLANs 10/20/30 with SNAT to the outside
- [ ] Inspect: `bridge -compressvlans vlan show`, `bridge fdb show`, `ip -d link`, `pvesh get /nodes/<n>/network`
- [ ] Proxmox SDN: VLAN zone, then a second PVE node and a **VXLAN/EVPN** zone across the VNet
- [ ] Create the `proxmox-net` skill; optionally a read-only Proxmox MCP (evaluate `lidless-labs/proxmox-mcp`)
- [ ] *Ref:* [Network Configuration](https://pve.proxmox.com/wiki/Network_Configuration) · [SDN](https://pve.proxmox.com/pve-docs/chapter-pvesdn.html) · [API viewer](https://pve.proxmox.com/pve-docs/api-viewer/)

## Phase 6: Terraform for Proxmox

- [ ] `bpg/proxmox` provider with a dedicated API token (least-privilege role)
- [ ] Cloud-init VM template (Debian/Ubuntu cloud image, `qm disk import`)
- [ ] Module `proxmox-vm`: VLAN tag, cloud-init user, SSH key, IP from facts/NetBox
- [ ] *Ref:* [bpg/proxmox docs](https://registry.terraform.io/providers/bpg/proxmox/latest/docs)

## Phase 7: The integrated pipeline + migrations

- [ ] End-to-end: NetBox allocates IP/VLAN → Terraform builds VM → Ansible configures → NetBox reconciled
- [ ] Backup/restore with `vzdump` and `qmrestore`; import a foreign disk with `qm disk import`
- [ ] Live migration within a cluster; cross-cluster `qm remote-migrate` (experimental: target bridge/storage mapping, API token, CPU type e.g. `x86-64-v2-AES`)
- [ ] Write a runbook in `docs/` for one migration you performed

## Phase 8+: Extend (pick by interest)

Packer (golden images) · HashiCorp Vault / Azure Key Vault (secrets) · Kubernetes / Talos ·
Prometheus + Grafana · Cloudflare · AKS · Policy as code (OPA / Azure Policy). Each one goes through `harness-extender`.
