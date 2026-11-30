# 03. Ansible: push a configuration over SSH

Day 1: configure. You need a server from 01a (`make deploy` below creates it and configures it in one go).

> **You will learn:** how Terraform and a configuration tool split the work, and what "idempotent" means.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, a DNS record in Cloudflare

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), including `make init`. Coming from 01b? Run `make init` (Terraform) to switch back.
- Reference: [ansible/README.md](../ansible/README.md).

## Steps
1. **Deploy.** Terraform creates the machine (Day 0), then Ansible configures it (Day 1).
   ```bash
   make deploy ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   # make up: terraform apply, as in 01a. Then make configure:
   cd ansible
   ansible-playbook -i inventory/staging.ini site.yml   # the inventory was written by Terraform
   ```
   </details>

   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`, then a `PLAY RECAP` with `failed=0` and a few tasks `changed`.
2. **Open the page.**
   ```bash
   make url ENV=staging
   ```
   **You should see:** `http://staging.demo.rjouhann.net`. Open it: an amber banner, and a footer that says `ansible`.
3. **Read the inventory Terraform wrote.**
   ```bash
   cat ansible/inventory/staging.ini
   ```
   **You should see:** a `[web]` group with one IP, and variables such as `demo_env=staging` and `demo_tool=ansible`.
4. **Run Ansible again.** This is idempotence.
   ```bash
   make configure ENV=staging
   ```
   **You should see:** all tasks `ok` and `changed=0`.
5. **Dry run.** `--check --diff` reports what would change, without changing it.
   ```bash
   cd ansible && ansible-playbook -i inventory/staging.ini site.yml --check --diff; cd ..
   ```
   **You should see:** `changed=0`. The task that fetches the page is skipped in check mode.

## Break it on purpose
1. Delete the page on the server, then `exit`:
   ```bash
   make ssh ENV=staging
   sudo rm /usr/share/nginx/html/index.html
   ```
   <details><summary>What make runs</summary>

   ```bash
   . hosts/staging.env   # HOST_IP, SSH_USER, SSH_KEY
   ssh -i $SSH_KEY -o StrictHostKeyChecking=accept-new $SSH_USER@$HOST_IP
   ```
   </details>

   Reload the browser: an nginx error.
2. Run Ansible again: `make configure ENV=staging`.
   **You should see:** one task `changed` (`Publish the page`), and the page is back.

## What just happened
- Ansible **pushes**: it ran from your laptop over SSH and left. No agent waits on the server.
- A **playbook** (`ansible/site.yml`) lists tasks. A **role** (`roles/webserver`) groups them. Each task calls a **module** (`dnf`, `copy`, `template`, `service`).
- Modules check before they act, so the second run changed nothing and the experiment fixed only the missing file.

## In real life
- Teams use Ansible for fleets, patching and one-off jobs, often from a central controller with a UI (AWX, Ansible Automation Platform).
- Inventories are usually generated from the cloud. Changes are reviewed with `--check --diff`.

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

Next: [04 Puppet and Chef](04-puppet-chef.md).
