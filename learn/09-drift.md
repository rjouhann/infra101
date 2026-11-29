# 09. Drift: find out when reality no longer matches the code

> **You will learn:** what drift is, how to detect it, and how to fix it by applying the code again.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), and an AWS console login for the same account.
- Reference: [docs/ci.md](../docs/ci.md#drift-driftyml).

## Steps
1. **Deploy staging.** A drift check compares reality with the code, so something must exist.
   ```bash
   make deploy ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`
2. **Check for drift.** Nothing has changed yet.
   ```bash
   make drift ENV=staging
   ```
   **You should see:** `No drift (staging)`.
3. **Change something by hand.** Open the AWS console in region eu-north-1 (Stockholm).
   Go to EC2 > Instances, select the instance named `tf-ansible-staging`, then Actions > Instance settings > Manage tags.
   Add a tag `owner` with value `me`, and save.
4. **Check for drift again.**
   ```bash
   make drift ENV=staging
   ```
   **You should see:** `Drift found (staging): run make plan ENV=staging to see it`.
5. **See exactly what differs.**
   ```bash
   make plan ENV=staging
   ```
   **You should see:** something like `~ update in-place` on `aws_instance.web[0]`, with the `owner` tag shown as removed. The summary line should read `1 to change`.
6. **Fix it.** Applying the code removes what is not in the code.
   ```bash
   make up ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.`
7. **Check once more.**
   ```bash
   make drift ENV=staging
   ```
   **You should see:** `No drift (staging)`.

## Break it on purpose
1. Try a bigger change: in the console, open EC2 > Security Groups > `tf-ansible-staging` > Edit inbound rules, and add a rule: SSH from `0.0.0.0/0`.
   Run `make drift ENV=staging` (drift found), then `make policy ENV=staging`.
   **You should see:** the policy passes. It checks the plan, and the plan removes the open rule. Policy checks what you are about to do, drift checks what already happened.
   Fix it with `make up ENV=staging`.
2. Change something Terraform does not manage: delete the page on the server.
   ```bash
   make ssh ENV=staging
   ```
   ```bash
   sudo rm /usr/share/nginx/html/index.html
   ```
   Type `exit`, then run `make drift ENV=staging`.
   **You should see:** `No drift (staging)`. Terraform does not see inside the machine. `make configure ENV=staging` repairs it.

## What just happened
- **Drift** is a gap between the code and the real infrastructure. Here you caused it with a click in the console.
- `make drift` runs a plan and reads its exit code: 0 means no changes, 2 means drift, 1 means an error. Nothing is changed.
- Applying the code again corrects the drift. The code is the source of truth.
- Terraform only sees what it manages (machine, firewall, DNS). Inside the machine is the job of Ansible, Puppet or Chef, so you need a check there too.
- Compared with Argo CD in step 06: Argo CD corrects drift automatically (self-heal). Terraform only reports it here, and a person decides to apply.

## In real life
- A scheduled job runs a plan on every environment, daily or hourly. Drift opens a ticket or an alert. This repo does it with a GitHub workflow (`drift.yml`, daily at 06:00 UTC).
- Teams argue about drift: sometimes the console change was an emergency fix, and the code must follow it, not undo it.
- Locking down console access reduces drift. Some teams make production read-only for humans.
- Auto-correcting drift is safer for small things (tags) than for big ones (a database).
- Words to know: **drift**, **source of truth**, **reconcile**, **break-glass access**.

## Clean up
```bash
make down ENV=staging
```
**You should see:** `Destroy complete!`

## Check yourself
1. What exit code does a plan with drift return?
2. Why did the policy pass in the second experiment?
3. Why did `make drift` not see the deleted page?

<details><summary>Answers</summary>

1. Exit code 2 (`-detailed-exitcode`). 0 means no changes, 1 means an error.
2. Policy checks the plan, and the plan removes the open rule.
3. Terraform does not manage what is inside the machine. A configuration tool does.
</details>

Next: [10 Vault](10-vault.md).
