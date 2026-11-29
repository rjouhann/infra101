# 07. Policy as code: rules checked before anything is created

> **You will learn:** how written rules stop a bad change on the plan, before it costs anything.
> **Time:** about 10 minutes · **Cost:** free, plan only · **Creates in AWS:** nothing

## Before you start
- `brew install conftest opa` and `make init` done ([00 Start here](00-start-here.md)).
- Reference: [policy/README.md](../policy/README.md).

## Steps
1. **Read the rules.** There are five. Three are about size, SSH and disk encryption.
   ```bash
   grep -n "^deny\|^warn" policy/terraform.rego
   ```
   **You should see:** several `deny contains msg if {` lines and one `warn contains msg if {`.
2. **Run the rules' own tests.** They use tiny fake plans.
   ```bash
   opa test policy/ -v
   ```
   **You should see:** a list of `PASS` lines and a final `PASS: N/N`.
3. **Check a real plan.** The script plans `staging` (nothing is applied), turns the plan into JSON and runs conftest on it.
   ```bash
   make policy ENV=staging
   ```
   **You should see:** conftest ends with a summary of tests passed and `0 failures`, something like `... passed, 0 warnings, 0 failures`.
4. **Break a rule on purpose.** Open `terraform/variables.tf`. In `local.tools`, change the `ansible` instance type from `"t3.micro"` to `"t3.large"`. Save.
5. **Check again.**
   ```bash
   make policy ENV=staging
   ```
   **You should see:** `FAIL - ... aws_instance.web[0]: instance type "t3.large" is not allowed (use t3.micro, t3.small or t3.medium)`, and `make` ends with an error.
6. **Undo the edit.** Change `"t3.large"` back to `"t3.micro"` by hand and run `make policy ENV=staging` once more.
   **You should see:** the pass line again.

## Break it on purpose
1. Allow the bigger size as a policy change. In `policy/terraform.rego`, add `"t3.large"` to `allowed_types`. Set the type to `t3.large` again and run `make policy ENV=staging`.
   **You should see:** it passes. The policy itself is code: in a team, this edit would need a review.
2. Undo both edits by hand and run `make policy ENV=staging`. It passes again.

## What just happened
- Until now you used tools that create or configure things. This one **prevents** things.
- The rules are written in **Rego** and run by **OPA** through **conftest**. The input is the plan as JSON, so the check runs before any resource exists.
- A **deny** stops the change (conftest exits 1). A **warn** only prints.
- Compared with Packer or Helm: those make a good result easy. Policy makes a bad result impossible to merge.
- A rule is a file in Git. Changing a rule is itself a change that someone reviews (the experiment above).
- Nothing was created, so the check is free and fast.

## In real life
- Teams run these checks on every pull request (step 08) and block the merge on any deny.
- Typical rules: allowed regions, instance sizes, required tags, no public storage, encryption on, no open SSH.
- Some tools make policies mandatory per team and keep an audit trail. Sentinel and OPA are two policy languages.
- Exceptions go through a ticket: someone owns the rule and approves the exception.
- Words to know: **policy as code**, **guardrail**, **deny**, **warn**.

## Clean up
Nothing was created. Check that your edits are undone:
```bash
git diff --stat terraform/variables.tf policy/terraform.rego
```
**You should see:** no output.

## Check yourself
1. Why check the plan and not the live infrastructure?
2. What is the difference between deny and warn?
3. Who reviews a change to a rule?

<details><summary>Answers</summary>

1. The plan shows what will exist, so a violation is stopped before it is created.
2. Deny fails the check and stops the change. Warn is printed and the check still passes.
3. The same people who review other code: the rule is a file in Git.
</details>

Next: [08 CI](08-ci.md).
