# 11. OpenTofu: the open-source fork, same code

> **You will learn:** that OpenTofu reads the same Terraform code, and why the two tools keep separate state here.
> **Time:** about 10 minutes · **Cost:** free, plan only · **Creates in AWS:** nothing (only empty state files in your bucket)

## Before you start
- `brew install opentofu` and the one-time setup in [00 Start here](00-start-here.md).
- Reference: [docs/opentofu.md](../docs/opentofu.md).

## Steps
1. **Check the tool.**
   ```bash
   tofu version
   ```
   **You should see:** `OpenTofu v1.` and a version number.
2. **Initialize with OpenTofu.** `BIN=tofu` picks it, with its own provider cache and state path.
   ```bash
   make init BIN=tofu
   ```
   **You should see:** `OpenTofu has been successfully initialized!`
3. **Plan the same code.**
   ```bash
   make plan ENV=staging BIN=tofu
   ```
   **You should see:** the same kind of plan as Terraform, such as `Plan: 9 to add, 0 to change, 0 to destroy.`
4. **Look at the two state locations.** Use the bucket name from `local.mk`.
   ```bash
   aws s3 ls s3://<your state bucket>/terraform-ansible-demo/
   ```
   **You should see:** two prefixes, `env/` (Terraform) and `tofu-env/` (OpenTofu). `tofu-env/` appears once OpenTofu first writes state.
5. **See the two lock files.** Each tool records providers under its own registry name.
   ```bash
   ls -a terraform | grep lock
   ```
   **You should see:** `.terraform.lock.hcl` and `.terraform.lock.tofu.hcl`.

## Break it on purpose
1. If a Terraform environment is deployed, plan it with OpenTofu.
   ```bash
   make plan ENV=staging BIN=tofu
   ```
   **You should see:** `Plan: 9 to add` even though it exists: OpenTofu has its own empty state and does not know Terraform's machines.
2. That is why the states are apart. Never apply with both on the same environment: you would create everything twice.

## What just happened
- In 2023 Terraform moved from open source (MPL) to the Business Source License. The community forked the last open version: **OpenTofu**, under the Linux Foundation.
- Same language (`.tf`), providers and commands (`init`, `plan`, `apply`). You ran the same code with a different program.
- Differences: OpenTofu has built-in state encryption and its own provider registry.
- `BIN=tofu` keeps a separate state path (`tofu-env/`) and cache, so trying it is safe.
- `opentofu/tofu.sh` swaps in OpenTofu's lock file for each run, then puts Terraform's back.

## In real life
- Teams choose by licence, support, features and tooling. The code is nearly the same, so switching is a project, not a rewrite.
- A migration moves the state to the new tool and checks that `plan` shows no changes.
- Many pipelines let a variable pick the binary, as `BIN` does here.
- Words to know: **fork**, **BSL**, **MPL**, **state encryption**, **provider registry**.

## Clean up
Nothing was created in AWS. If you deployed an environment earlier, check that nothing is left:
```bash
aws ec2 describe-instances --region eu-north-1 \
  --filters Name=tag:project,Values=terraform-ansible-demo Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId' --output text
```
**You should see:** no output. If something shows, run `make down ENV=<env> TOOL=<tool>`.

## Check yourself
1. Why did OpenTofu appear?
2. Why does the lab keep separate state for the two tools?
3. What goes wrong if both apply to the same environment?

<details><summary>Answers</summary>

1. HashiCorp changed Terraform's licence in 2023 and the community forked the last open version.
2. So the tools never share or overwrite each other's state.
3. Each thinks nothing exists and creates everything again.
</details>

Next: step 12, the [pipeline scenario](12-pipeline.md).
