# Architecture

## 1. Where things run (computer-independent by design)

```mermaid
flowchart LR
  subgraph You["You (any browser / phone)"]
    CC["Claude Code<br/>web / mobile<br/>(authoring, linting, tutoring)"]
    CS["Azure Cloud Shell<br/>(one-off human ops)"]
    GHUI["GitHub UI<br/>(review PRs, approve applies)"]
  end

  subgraph GH["GitHub: Silverx008/IAC"]
    Repo[("repo<br/>code + docs + labs")]
    CI["Actions: ci.yml<br/>fmt · validate · tflint · checkov · hook tests"]
    TFL["Actions: terraform-lab.yml<br/>plan on PR · apply on approval"]
  end

  subgraph AZ["Azure subscription"]
    ST[("rg-iaclab-tfstate<br/>state storage<br/>Entra auth only")]
    LAB["rg-iaclab-lab<br/>VNet · VMs · NetBox · Proxmox"]
  end

  CC -- "git push branch" --> Repo
  CS -- "bootstrap once" --> ST
  CS -- "bootstrap once" --> LAB
  Repo --> CI
  Repo --> TFL
  GHUI -- "approve azure-lab env" --> TFL
  TFL -- "OIDC: plan identity (Reader)" --> LAB
  TFL -- "OIDC: apply identity (Contributor, RG-scoped)" --> LAB
  TFL -- "state read/write + lock" --> ST
```

| Component | Role | Holds credentials? |
|---|---|---|
| Claude Code session | Writes code, runs fmt/validate/tflint, explains plans, tutors | **No** Azure creds |
| GitHub Actions | The only automated writer to Azure | Short-lived OIDC tokens, no stored secrets |
| Azure Cloud Shell | Human-only bootstrap, emergency break-glass | Your own login |
| Remote state | `rg-iaclab-tfstate`, versioned blobs, soft delete, no account keys | n/a |

## 2. Trust boundaries (defense in depth)

1. **No credentials in sessions.** Even if the agent ignored every instruction, it has nothing to
   authenticate with.
2. **Hook guard.** `.claude/hooks/guard-commands.sh` denies or asks on mutating commands. It's a
   guardrail against mistakes, not a security boundary.
3. **PR review.** Every change is a diff you read; CI posts the plan.
4. **Split identities.** PR plans use a Reader identity; only the gated environment gets
   Contributor.
5. **RG-scoped RBAC.** The apply identity can't touch anything outside `rg-iaclab-lab`, can't
   assign roles, and can't create resource groups.
6. **Budget alerts.** Email at 50/80/100% of the monthly budget.

## 3. Data flow (target state, Phase 7)

```mermaid
flowchart LR
  NB["NetBox<br/>(Source of Truth)<br/>prefixes · VLANs · IPs · VMs"] -->|"query free IP/VLAN"| TF["Terraform<br/>Azure + bpg/proxmox"]
  TF -->|"create VMs / networks"| INF["Azure VMs<br/>Proxmox VE guests"]
  TF -->|"outputs / inventory"| AN["Ansible<br/>config & day-2"]
  AN -->|"configure"| INF
  AN -->|"reconcile: register IPs, status"| NB
```

Until Phase 4, `lab/facts.yaml` plays NetBox's role. Terraform reads it with `yamldecode()`.

## 4. Lab topology on Azure

```
VNet 10.42.0.0/16 (vnet-iaclab-lab)  ── Azure routes L3 only: no VLAN tags, no unknown MACs
├── snet-mgmt      10.42.0.0/24   jump/Ansible control node (Phase 3)
├── snet-services  10.42.1.0/24   NetBox VM (Phase 4)
└── snet-proxmox   10.42.10.0/24  nested Proxmox VE host(s) (Phase 5)
                                   └── vmbr1: VLAN-aware bridge (inside the host only)
                                        ├── VLAN 10 servers  10.50.10.0/24
                                        ├── VLAN 20 clients  10.50.20.0/24
                                        ├── VLAN 30 dmz      10.50.30.0/24
                                        └── VLAN 99 transit  10.50.99.0/24 → OPNsense/VyOS guest
```

### Constraints you'll learn from (Proxmox nested on Azure)

- **Nested virtualization** needs a VM size that supports it (generally Intel-based D/E-series v3
  and newer; check "Nested virtualization: Supported" on the size's docs page). B-series doesn't.
  If KVM isn't available inside the VM, check the size and try security type *Standard*.
- **No L2 to the outside.** Azure drops frames from MACs it didn't assign and doesn't carry
  802.1Q tags. So `vmbr0` (bound to the Azure NIC) carries only the host's own IP, and guests live
  on **`vmbr1` (VLAN-aware, no physical port)**. They reach the outside through a routing guest
  (OPNsense/VyOS) or Proxmox SDN with SNAT. That's a realistic router-on-a-stick lab, and the
  VLAN, bridge and trunk concepts carry over 1:1 to physical hardware.
- **Multi-node labs:** two PVE VMs in `snet-proxmox` can build a **VXLAN/EVPN SDN zone** over the
  routed VNet, which is exactly what VXLAN exists for. This also enables `qm remote-migrate` and
  cluster migration exercises.
- **Access:** no public IPs by default. Use Tailscale on the jump host, or a temporary NSG rule
  restricted to your current IP. Azure Bastion works too but bills hourly.
- **Cost:** a 4–8 vCPU D-series VM bills per hour while running. Use auto-shutdown schedules,
  deallocate when idle (`stopped` ≠ `deallocated`), and consider Spot VMs for disposable nodes.
