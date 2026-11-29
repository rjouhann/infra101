# Policy as code

**Policy as code** means writing your rules ("no instance bigger than t3.medium", "SSH never open to the world") as
files that a program checks automatically, instead of as a wiki page people must remember. The check runs on the
Terraform **plan**, before anything is created, so a bad change is stopped early and for free.

## The tools

- **OPA** (Open Policy Agent) is a generic rule engine. Rules are written in **Rego**.
- **conftest** runs OPA rules against config files. Here, the input is the plan as JSON (`terraform show -json`).
- A rule is either a **deny** (a violation: conftest exits 1, the change should not go ahead) or a **warn**
  (printed, but the check still passes).

## Files

- `terraform.rego`: the 5 rules (allowed instance types, no SSH open to 0.0.0.0/0, encrypted root disk,
  `project` tag, warning for t3.medium in prod). Every message names the resource, e.g. `aws_instance.web[0]` (the instance has an index because it uses `count`).
- `terraform_test.rego`: unit tests with tiny fake plans (pass and fail cases). Run `opa test policy/ -v`.
- `check.sh <env>`: plans the environment (nothing is applied), converts the plan to JSON in `policy/.out/`
  (git-ignored) and runs conftest. Its exit code is conftest's.

## Run it

```
export AWS_PROFILE=... CLOUDFLARE_API_TOKEN=...   # `make policy` does this from local.mk
./policy/check.sh staging
```

## Where this runs in real life

- **Locally**, like here, before you apply.
- **In CI on pull requests**: the pipeline plans, runs conftest, and blocks the merge on any deny.
- **In commercial tools**: HCP Terraform (Sentinel or OPA policies), Spacelift and env0 run policies on every plan
  and can make them mandatory, with audit trails and per-team scopes.

## Exercise

1. Run `./policy/check.sh staging`: it passes.
2. The instance type comes from `local.tools` in `terraform/variables.tf` (not from a variable). Temporarily change
   `ansible = { instance_type = "t3.micro", ... }` to `"t3.large"`.
3. Run the check again: it fails with `aws_instance.web[0]: instance type "t3.large" is not allowed`.
4. Revert the change (`git checkout terraform/variables.tf`) and see it pass again.
5. Bonus: add `t3.large` to `allowed_types` in `terraform.rego`, rerun, and see how a policy change is itself a reviewed code change.
