# 01. Ansible: push a configuration over SSH

> **You will learn:** how Terraform and a configuration tool split the work, and what "idempotent" looks like.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record in Cloudflare

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), including `make init`.
- Reference: [ansible/README.md](../ansible/README.md).

## Steps
1. **Preview what Terraform will build.** A plan changes nothing. It shows you the work first.
   ```bash
   make plan ENV=staging
   ```
   **You should see:** `Plan: 9 to add, 0 to change, 0 to destroy.` (instance, security group, key pair, DNS record, and the key, inventory and host files Terraform writes for the tools).
2. **Deploy.** Terraform creates the machine, then Ansible configures it.
   ```bash
   make deploy ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`, then an Ansible run ending with a `PLAY RECAP` line with `failed=0` and a few tasks marked `changed`.
3. **Open the page.** Print the address, then open it in your browser.
   ```bash
   make url ENV=staging
   ```
   **You should see:** `http://staging.demo.rjouhann.net`. The page loads with an amber banner. Its footer says `ansible`.
4. **Read what Terraform wrote for Ansible.** The inventory is the list of machines to configure.
   ```bash
   cat ansible/inventory/staging.ini
   ```
   **You should see:** a `[web]` group with one IP, and `demo_env=staging`, `demo_tool=ansible` and similar variables.
5. **Run Ansible again.** Nothing should change: this is idempotence.
   ```bash
   make configure ENV=staging
   ```
   **You should see:** the same tasks, all `ok`, and `changed=0` in the `PLAY RECAP`.
6. **Dry run with `--check --diff`.** It reports what would change without changing it.
   ```bash
   cd ansible && ansible-playbook -i inventory/staging.ini site.yml --check --diff; cd ..
   ```
   **You should see:** `changed=0`. The post-task that fetches the page is skipped in check mode.
7. **Look at the machine.** Open a shell on it.
   ```bash
   make ssh ENV=staging
   ```
   **You should see:** an Amazon Linux prompt. Run `systemctl status nginx` to see it running, then `exit`.

## Break it on purpose
1. Log in (`make ssh ENV=staging`) and delete the page:
   ```bash
   sudo rm /usr/share/nginx/html/index.html
   ```
   Reload the browser: the page is gone (an nginx error). Type `exit`.
2. Put it back by running Ansible again:
   ```bash
   make configure ENV=staging
   ```
   **You should see:** one task `changed` (`Publish the page`), then the page is back.

## What just happened
- Terraform built the machine and wrote the inventory. Ansible read that inventory and connected over SSH.
- Ansible **pushes**: you ran it from your laptop, it reached out, did the work and left. There is no program waiting on the server (**agentless**).
- A **playbook** (`ansible/site.yml`) lists tasks. A **role** (`roles/webserver`) groups them. Each task uses a **module** (`dnf`, `copy`, `template`, `service`).
- Modules check before they act. That is why the second run changed nothing, and why step 2 of the experiment fixed only the missing file.
- Ansible tasks run in the order written, top to bottom.
- Terraform and Ansible are complements: one creates the machine, the other fills it.
- More in the [Ansible reference](../ansible/README.md).

## In real life
- Teams use Ansible to configure fleets, patch servers and run one-off jobs, often from a central controller with a UI, such as Red Hat Ansible Automation Platform or AWX.
- Inventories are usually generated from the cloud (all machines with a tag), not written by hand.
- Check mode (`--check --diff`) is how teams review a change before they run it.
- This lab configures one machine once. Real teams run playbooks on a schedule and on every new machine, and an orchestrator or a ticket often starts them.

## Clean up
```bash
make down ENV=staging
```
**You should see:** `Destroy complete! Resources: 9 destroyed.`

## Check yourself
1. What did Terraform do, and what did Ansible do?
2. Why was `changed` equal to 0 on the second run?
3. What does `--check --diff` do?

<details><summary>Answers</summary>

1. Terraform created the machine, firewall and DNS record. Ansible installed nginx and placed the page.
2. Each module compared the current state with the wanted one and found nothing to do.
3. It shows what would change, with a diff of file contents, and changes nothing.
</details>

Next: [02 Puppet](02-puppet.md).
