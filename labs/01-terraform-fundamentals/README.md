# Lab 01: Terraform fundamentals (local only, free)

**Goal:** understand the Terraform core loop (`init → plan → apply → destroy`), state, drift,
and the expression language before touching Azure.
**Time:** 2–3 h. **Cost:** €0. **Needs:** only the `terraform` binary.

Run everything inside `labs/01-terraform-fundamentals/starter/`. You can do it in a Claude Code
cloud session (ask Claude to run each step, *after* you predict the outcome), in Azure Cloud Shell,
or on any machine.

> **Rule for every step:** write down what you *expect* to happen before running it.
> Comparing prediction to reality is where the learning happens.

## Part A: the core loop

1. `terraform init`. What appeared on disk? Look at `.terraform/` and `.terraform.lock.hcl`.
   Why should the lock file be committed but `.terraform/` not?
2. `terraform plan`. How many resources will be created? Which values are "(known after apply)",
   and why?
3. `terraform apply`. Open `out/ip-plan.md` and `terraform.tfstate`. Find `random_pet` in the
   state file.
4. Run `terraform apply` again. Why does nothing change? (**Idempotency**, the most important word
   in this whole repo.)

## Part B: state and drift

5. Delete `out/ip-plan.md` by hand. Run `terraform plan`. What does Terraform propose, and how did
   it know?
6. Run `terraform state list` and `terraform state show random_pet.lab_name`.
7. Change `length = 2` to `length = 3` in `random_pet`. Plan. Why is it a **replace** (`-/+`) and
   not an in-place update? Find the words "forces replacement".

## Part C: expressions (edit `main.tf`)

8. The IP plan table is sorted by VLAN *name*. Make it sort by VLAN ID instead.
   Hint: build a map keyed by `format("%04d", v.vid)`.
9. Add a `dhcp_range` attribute per VLAN: `.100` to `.199` of each prefix, using `cidrhost()`.
10. Add a VLAN `{ vid: 40, name: storage, prefix: 10.50.40.0/24 }` to `lab/facts.yaml`. Plan. Note
    that you changed *data*, not *code*, and the infrastructure followed. That's the
    Source-of-Truth pattern you'll scale up with NetBox in Phase 4. (Revert it afterwards or keep it
    on purpose.)
11. Add a `validation` block to `facts_file`'s consumer: fail if any VID is outside 2–4094.

## Part D: clean up

12. `terraform destroy`. What's left in `terraform.tfstate` afterwards?

## Check yourself

- [ ] I can explain the difference between *configuration*, *state*, and *real infrastructure*.
- [ ] I can read a plan and spot create (`+`), update (`~`), replace (`-/+`) and destroy (`-`).
- [ ] I know why `terraform.tfstate` must never be committed (it can contain secrets).
- [ ] I solved steps 8–11 without copying a solution.

**References:** [Terraform language docs](https://developer.hashicorp.com/terraform/language) ·
[Expressions](https://developer.hashicorp.com/terraform/language/expressions) ·
[Built-in functions](https://developer.hashicorp.com/terraform/language/functions) ·
[State](https://developer.hashicorp.com/terraform/language/state)

**Next:** [Lab 02: Azure bootstrap](../02-azure-bootstrap/README.md)
