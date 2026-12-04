# 02. Policy: rules checked before anything is created (Day 0)

> **You will learn:** how written rules stop a bad change on the plan, before it costs anything.
> **Time:** about 10 minutes · **Cost:** free, plan only · **Creates in AWS:** nothing

## Before you start
- `brew install conftest opa` and `make init` done ([00 Start here](00-start-here.md)). Coming from 01b? Run `make init` (Terraform) to switch the folder back.
- Reference: [policy/README.md](../policy/README.md).

## Steps
1. **Read the rules.** There are five, including instance size, open SSH and disk encryption.
   ```bash
   grep -n "^deny\|^warn" policy/terraform.rego
   ```
   **You should see:** several `deny contains msg if {` lines and one `warn contains msg if {`.
2. **Run the rules' own tests.** They use tiny fake plans.
   ```bash
   opa test policy/ -v
   ```
   **You should see:** `PASS` lines and a final `PASS: N/N`.
3. **Check a real plan.** The script plans `staging` (nothing is applied), turns the plan into JSON and runs conftest.
   ```bash
   make policy ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd terraform/envs/staging
   terraform plan -input=false -lock-timeout=5m -out=../policy/.out/tfplan
   terraform show -json ../policy/.out/tfplan > ../policy/.out/plan.json   # the plan as JSON
   conftest test --policy ../policy ../policy/.out/plan.json                # deny rules fail the run, warn rules only print
   ```
   </details>

   **You should see:** a conftest summary like `... passed, 0 warnings, 0 failures`.
4. **Break a rule.** In `terraform/modules/web/variables.tf`, in `local.tools`, change the `ansible` instance type from `"t3.micro"` to `"t3.large"`. Save.
5. **Check again.**
   ```bash
   make policy ENV=staging
   ```
   **You should see:** `FAIL - ... module.web.aws_instance.web[0]: instance type "t3.large" is not allowed (use t3.micro, t3.small or t3.medium)`, and `make` ends with an error.
6. **Undo the edit** by hand (`"t3.large"` back to `"t3.micro"`) and run `make policy ENV=staging`.
   **You should see:** the pass line again.

## Break it on purpose
1. Allow the size as a policy change: add `"t3.large"` to `allowed_types` in `policy/terraform.rego`, set the type to `t3.large` again and run `make policy ENV=staging`.
   **You should see:** it passes. The policy is code: in a team, this edit needs a review.
2. Undo both edits by hand and run `make policy ENV=staging`. It passes again.

## What just happened
- Earlier tools create or configure things. This one **prevents** things.
- The rules are written in **Rego** and run by **OPA** through **conftest**. The input is the plan as JSON, so the check runs before any resource exists.
- A **deny** stops the change (conftest exits 1). A **warn** only prints.
- A rule is a file in Git, so changing a rule is a change someone reviews.
- Nothing was created, so the check is free and fast.

## In real life
- Teams run these checks on every pull request (see [docs/ci.md](../docs/ci.md)) and block the merge on any deny.
- Typical rules: allowed regions, instance sizes, required tags, no public storage, encryption on, no open SSH.
- Sentinel and OPA are two policy languages. Some tools make policies mandatory per team, with an audit trail.
- Exceptions go through a ticket: someone owns the rule and approves the exception.
- Words to know: **policy as code**, **guardrail**, **deny**, **warn**.

## Clean up
Nothing was created. Check that your edits are undone:
```bash
git diff --stat terraform/modules/web/variables.tf policy/terraform.rego
```
**You should see:** no output.

## Check yourself
1. Why check the plan and not the live infrastructure?
2. What is the difference between deny and warn?
3. Who reviews a change to a rule?

<details><summary>Answers</summary>

1. The plan shows what will exist, so a violation is stopped before it is created. Lab [08](08-drift-policy.md) runs the same rules on the live infrastructure, to catch a rule broken by hand later.
2. Deny fails the check and stops the change. Warn prints and the check still passes.
3. The same people who review other code: the rule is a file in Git.
</details>

Next: [03 Ansible](03-ansible.md) (Day 1: configure).
