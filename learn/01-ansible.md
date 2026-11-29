# 01. Ansible: push a configuration over SSH

> **You will learn:** how Terraform and a configuration tool split the work, and what "idempotent" looks like.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record in Cloudflare

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), including `make init`.
- Reference: [ansible/README.md](../ansible/README.md).

## Steps
1. **Preview what Terraform will build.** A plan changes nothing.
   ```bash
   make plan ENV=staging
   ```
   **You should see:** `Plan: 9 to add, 0 to change, 0 to destroy.` (instance, security group, key pair, DNS record, plus the key, inventory and host files Terraform writes).
2. **Deploy.** Terraform creates the machine, then Ansible configures it.
   ```bash
   make deploy ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`, then an Ansible run ending with a `PLAY RECAP` with `failed=0` and a few tasks `changed`.
3. **Open the page.**
   ```bash
   make url ENV=staging
   ```
   **You should see:** `http://staging.demo.rjouhann.net`. Open it: an amber banner, and a footer that says `ansible`.
4. **Read the inventory Terraform wrote.** It lists the machines to configure.
   ```bash
   cat ansible/inventory/staging.ini
   ```
   **You should see:** a `[web]` group with one IP, and variables such as `demo_env=staging` and `demo_tool=ansible`.
5. **Run Ansible again.** This is idempotence.
   ```bash
   make configure ENV=staging
   ```
   **You should see:** all tasks `ok` and `changed=0` in the `PLAY RECAP`.
6. **Dry run.** `--check --diff` reports what would change, without changing it.
   ```bash
   cd ansible && ansible-playbook -i inventory/staging.ini site.yml --check --diff; cd ..
   ```
   **You should see:** `changed=0`. The task that fetches the page is skipped in check mode.
7. **Look at the machine.**
   ```bash
   make ssh ENV=staging
   ```
   **You should see:** an Amazon Linux prompt. Run `systemctl status nginx`, then `exit`.

## Break it on purpose
1. Log in (`make ssh ENV=staging`) and delete the page, then `exit`:
   ```bash
   sudo rm /usr/share/nginx/html/index.html
   ```
   Reload the browser: an nginx error.
2. Run Ansible again:
   ```bash
   make configure ENV=staging
   ```
   **You should see:** one task `changed` (`Publish the page`), and the page is back.

## What just happened
- Terraform built the machine and wrote the inventory. Ansible read it and connected over SSH.
- Ansible **pushes**: it ran from your laptop and left. Nothing waits on the server (**agentless**).
- A **playbook** (`ansible/site.yml`) lists tasks. A **role** (`roles/webserver`) groups them. Each task calls a **module** (`dnf`, `copy`, `template`, `service`).
- Modules check before they act. So the second run changed nothing, and the experiment fixed only the missing file.
- More in the [Ansible reference](../ansible/README.md).

## In real life
- Teams use Ansible to configure fleets, patch servers and run one-off jobs, often from a central controller with a UI (Red Hat Ansible Automation Platform, AWX).
- Inventories are usually generated from the cloud, and changes are reviewed with `--check --diff`.
- Here you configure one machine once. Real teams run playbooks on a schedule and on every new machine, often started by an orchestrator or a ticket.

## Clean up
```bash
make down ENV=staging
```
**You should see:** `Destroy complete! Resources: 9 destroyed.`

## Check yourself
1. What did Terraform do, and what did Ansible do?
2. Why was `changed` 0 on the second run?
3. What does `--check --diff` do?

<details><summary>Answers</summary>

1. Terraform created the machine, firewall and DNS record. Ansible installed nginx and placed the page.
2. Each module compared the current state with the wanted one and found nothing to do.
3. It shows what would change, with a diff of file contents, and changes nothing.
</details>

Next: [02 Puppet](02-puppet.md).
