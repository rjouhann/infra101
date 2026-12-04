# Policy as code

**Policy as code**: rules ("no instance bigger than t3.medium", "SSH never open to the world") written as files that a program checks, instead of a wiki page. The check runs on the Terraform **plan**, before anything is created, so a bad change stops early and for free. The same rules also run on the **live state**, to catch a rule broken by a manual change later.

## The tools

- **OPA** (Open Policy Agent) is a generic rule engine. Rules are written in **Rego**.
- **conftest** runs OPA rules against config files. Here the input is JSON from `terraform show -json`: either a plan or the refreshed state.
- A **deny** is a violation: conftest exits 1 and the change should not go ahead. A **warn** prints, and the check still passes.

## Files

- `terraform.rego`: the 5 rules, which work on both inputs (allowed instance types, no SSH open to 0.0.0.0/0, encrypted root disk, `project` tag, warning for t3.medium in prod). Messages name the resource, e.g. `module.web.aws_instance.web[0]` (in the module, indexed because the instance uses `count`).
- `terraform_test.rego`: unit tests with tiny fake plans and states. Run `opa test policy/ -v`.
- `check.sh <env>`: plans the environment (nothing is applied), writes the plan as JSON to `policy/.out/` (git-ignored) and runs conftest. Its exit code is conftest's.
- `audit.sh <env>`: the same rules on the live infrastructure. A refresh-only plan (nothing is applied) makes Terraform read the real resources, the refreshed state goes to `policy/.out/state.json`, and conftest checks it. Run it with `make audit ENV=<env>`.

## Run it

```
export AWS_PROFILE=... CLOUDFLARE_API_TOKEN=...   # `make policy` and `make audit` do this from local.mk
./policy/check.sh staging    # the plan
./policy/audit.sh staging    # the live infrastructure (needs jq)
```

How the rules read both inputs: a plan lists `resource_changes[]` and the rules read `change.after`. A state lists `values.root_module.resources[]`, plus `child_modules[]`. `terraform.rego` turns either into one list of resources, so each rule is written once.

## In real life

- **Locally**, as here, before you apply.
- **On a schedule against the live account**: run the audit daily, as the drift check does, and page the owner on a deny. Tools such as AWS Config, Cloud Custodian and Steampipe do this at larger scale.
- **In CI on pull requests**: plan, run conftest, block the merge on any deny.
- **In commercial tools**: HCP Terraform (Sentinel or OPA), Spacelift and env0 run policies on every plan, can make them mandatory, and add audit trails and per-team scopes.

## Exercise

1. Run `./policy/check.sh staging`: it passes.
2. The instance type comes from `local.tools` in `terraform/modules/web/variables.tf`. Temporarily change `ansible = { instance_type = "t3.micro", ... }` to `"t3.large"`.
3. Run the check again: it fails with `module.web.aws_instance.web[0]: instance type "t3.large" is not allowed`.
4. Revert (`git checkout terraform/modules/web/variables.tf`) and see it pass.
5. Bonus: add `t3.large` to `allowed_types` in `terraform.rego` and rerun. A policy change is itself a reviewed code change.

Walkthrough: [learn/02-policy.md](../learn/02-policy.md).
