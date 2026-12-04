# 08. Drift and policy (Day 2)

> **You will learn:** how to detect infrastructure that no longer matches the code, and how to check the live infrastructure against your policy rules.
> **Time:** about 25 minutes · **Cost:** about 1 cent per hour (t3.micro), for both parts · **Creates in AWS:** part A: 1 EC2 instance, a security group, a key pair, plus a DNS record. Part B: nothing new, it uses the server from part A and adds one security group rule by hand, which `make up` removes again

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), and an AWS console login for the same account.
- Part B needs `conftest` and `opa` (`brew install conftest opa`, from [02 Policy](02-policy.md)), and the server from part A. Do part B before you clean up.
- Reference: [policy/README.md](../policy/README.md).

## Part A. Drift

1. **Deploy staging.** A drift check compares reality with the code, so something must exist.
   ```bash
   make deploy ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`
2. **Check for drift.**
   ```bash
   make drift ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
   export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
   cd terraform/envs/staging
   terraform plan -detailed-exitcode -input=false -lock-timeout=5m > /dev/null; echo $?   # 0 no drift, 2 drift, 1 error
   ```
   </details>

   **You should see:** `No drift (staging)`.
3. **Change something by hand.** In the AWS console, your Region (eu-north-1 by default), open EC2 > Instances, select `tf-ansible-staging`, then Actions > Instance settings > Manage tags. Add a tag `owner` with value `me`.
4. **Check again.**
   ```bash
   make drift ENV=staging
   ```
   **You should see:** `Drift found (staging): run make plan ENV=staging to see it`.
5. **See what differs, then fix it.** Applying the code removes what the code does not have.
   ```bash
   make plan ENV=staging
   make up ENV=staging
   ```
   **You should see:** `~ update in-place` on `module.web.aws_instance.web[0]` with `1 to change`, then `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.` Run `make drift ENV=staging` again: `No drift (staging)`.

Terraform does not see inside the machine. If you delete the page on the server, `make drift` still says `No drift`. `make configure ENV=staging` repairs it.

## Part B. Audit the live infrastructure

In lab 02 the rules checked a plan, before anything existed. Here the same rules check the infrastructure that runs now. This catches a rule that someone broke by hand after the deploy.

1. **Audit the live infrastructure.** The server from part A is still running.
   ```bash
   make audit ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
   export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
   cd terraform/envs/staging
   terraform plan -refresh-only -input=false -lock-timeout=5m -out=../../../policy/.out/audit.tfplan   # reads the real resources, changes nothing
   terraform show -json ../../../policy/.out/audit.tfplan | jq '{values: .prior_state.values}' > ../../../policy/.out/state.json   # the refreshed state
   conftest test --policy ../../../policy ../../../policy/.out/state.json   # the same rules as lab 02, on the live state
   ```
   </details>

   **You should see:** a conftest summary like `... passed, 0 warnings, 0 failures`.
2. **Break a rule by hand.** Do what someone in the console could do: open SSH to the whole internet on the server's security group.
   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   sg=$(terraform -chdir=terraform/envs/staging output -raw security_group_id)
   aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 22 --cidr 0.0.0.0/0
   ```
   **You should see:** JSON with `"Return": true` and a new rule with `"CidrIpv4": "0.0.0.0/0"`.
3. **Look for the problem two ways.**
   ```bash
   make drift ENV=staging
   make audit ENV=staging
   ```
   **You should see:** `Drift found (staging): run make plan ENV=staging to see it`, then `FAIL - ... module.web.aws_security_group.web: SSH (port 22) is open to 0.0.0.0/0, restrict it to your own IP`. `make audit` ends with an error.

   The two checks tell you different things. **Drift** says something changed. **Audit** says what changed breaks a rule, so you know it is urgent. A harmless change, such as a tag, shows as drift but passes the audit.
4. **Repair it.** Terraform puts back the rules from the code.
   ```bash
   make up ENV=staging
   make audit ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.` (the security group), then the audit passes again.

**Break it on purpose.** Add the tag `owner` with value `me` in the console again, as in part A. Run `make drift ENV=staging` and `make audit ENV=staging`. **You should see:** `Drift found (staging)`, but the audit passes: a tag breaks no rule. Fix it with `make up ENV=staging`.

## What just happened
- **Drift** is a gap between code and reality. `make drift` runs a plan and reads its exit code: 0 no changes, 2 drift, 1 error. The code is the source of truth.
- A **refresh-only plan** asks Terraform to read the real resources and update its picture of them. It never changes anything. Its result is the live state as JSON.
- `make audit` feeds that state to the **same rules** that `make policy` feeds a plan. One rule file, two moments: before you create, and after, while it runs.
- Policy at plan time checks what you are about to do. Audit checks what already happened, including changes that never went through the code.

## In real life
- A scheduled job plans every environment daily (this repo: `drift.yml`, 06:00 UTC). Drift opens a ticket. Sometimes a console change was an emergency fix and the code must follow it.
- **CI plans on every pull request**, so the reviewer sees the plan next to the code diff. Apply happens after approval, often with a change ticket. The CI job logs in to AWS with **OIDC**: a short-lived GitHub token is traded for AWS credentials that last an hour, so no AWS key is stored in GitHub. This repo has such a workflow; setting it up is optional, see [docs/ci.md](../docs/ci.md).
- **Continuous compliance** means the rules run all the time, not once. In AWS, **AWS Config** rules flag a resource when it changes. **Cloud Custodian** and **Steampipe** query the live account against your rules. Teams often write the OPA rules once and use them at plan time and at run time, so the two never disagree.
- The result needs an owner. A failed audit pages the on-call person, or opens a ticket for the team that owns the resource. Many teams also fix it automatically, for example by closing the open port, and tell the owner afterward.
- Words to know: **drift**, **source of truth**, **CI**, **OIDC**, **refresh-only plan**, **continuous compliance**, **audit**, **policy as code**.

## Clean up
```bash
make down ENV=staging
```
**You should see:** `Destroy complete!`

## Check yourself
1. What exit code does a plan with drift return?
2. What does a refresh-only plan do to the infrastructure?
3. Why do `make policy` and `make audit` give the same verdict for the same rule?
4. A tag changed by hand shows as drift but passes the audit. Why is that useful?

<details><summary>Answers</summary>

1. Exit code 2 (`-detailed-exitcode`). 0 means no changes, 1 means an error.
2. Nothing. It only reads the real resources and updates Terraform's picture of them. It is never applied.
3. They run the same rule file. Only the input differs: a plan before the change, or the live state after it.
4. It tells you which drift is urgent. A rule violation needs action now, while a harmless change can wait for the next apply.
</details>

Back to the [start page](00-start-here.md).
