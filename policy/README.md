# Policy as code

**Policy as code**: rules ("no instance bigger than t3.medium", "SSH never open to the world") written as files that a program checks, instead of a wiki page. The check runs on the Terraform **plan**, before anything is created, so a bad change stops early and for free.

## The tools

- **OPA** (Open Policy Agent) is a generic rule engine. Rules are written in **Rego**.
- **conftest** runs OPA rules against config files. Here the input is the plan as JSON (`terraform show -json`).
- A **deny** is a violation: conftest exits 1 and the change should not go ahead. A **warn** prints, and the check still passes.

## Files

- `terraform.rego`: the 5 rules (allowed instance types, no SSH open to 0.0.0.0/0, encrypted root disk, `project` tag, warning for t3.medium in prod). Messages name the resource, e.g. `module.web.aws_instance.web[0]` (in the module, indexed because the instance uses `count`).
- `terraform_test.rego`: unit tests with tiny fake plans. Run `opa test policy/ -v`.
- `check.sh <env>`: plans the environment (nothing is applied), writes the plan as JSON to `policy/.out/` (git-ignored) and runs conftest. Its exit code is conftest's.

## Run it

```
export AWS_PROFILE=... CLOUDFLARE_API_TOKEN=...   # `make policy` does this from local.mk
./policy/check.sh staging
```

## In real life

- **Locally**, as here, before you apply.
- **In CI on pull requests**: plan, run conftest, block the merge on any deny.
- **In commercial tools**: HCP Terraform (Sentinel or OPA), Spacelift and env0 run policies on every plan, can make them mandatory, and add audit trails and per-team scopes.

## Exercise

1. Run `./policy/check.sh staging`: it passes.
2. The instance type comes from `local.tools` in `terraform/modules/web/variables.tf`. Temporarily change `ansible = { instance_type = "t3.micro", ... }` to `"t3.large"`.
3. Run the check again: it fails with `module.web.aws_instance.web[0]: instance type "t3.large" is not allowed`.
4. Revert (`git checkout terraform/modules/web/variables.tf`) and see it pass.
5. Bonus: add `t3.large` to `allowed_types` in `terraform.rego` and rerun. A policy change is itself a reviewed code change.

Walkthrough: [learn/02-policy.md](../learn/02-policy.md).
