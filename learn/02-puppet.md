# 02. Puppet: declare the state, let the tool decide

> **You will learn:** the difference between running commands in order (Ansible) and declaring a desired state (Puppet).
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record

## Before you start
- Step [01 Ansible](01-ansible.md) done, and `make down` run for it.
- Nothing to install locally: Puppet is installed on the instance by the script.
- Reference: [puppet/README.md](../puppet/README.md).

## Steps
1. **Deploy with Puppet.** `TOOL=puppet` tells Terraform and the Makefile which tool to use.
   ```bash
   make deploy ENV=staging TOOL=puppet
   ```
   **You should see:** `puppet: waiting for SSH on <ip>`, a long install of the agent, then a Puppet summary listing the changes.
2. **Open the page.**
   ```bash
   make url ENV=staging TOOL=puppet
   ```
   **You should see:** the same page as before. The footer now says `puppet`.
3. **Read the code.** It is short.
   ```bash
   cat puppet/modules/webserver/manifests/init.pp
   ```
   **You should see:** four blocks: `package`, two `file`, and `service`. Each says what must be true, not how.
4. **Run it again.** Idempotence, like with Ansible.
   ```bash
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** a short summary. Unlike the first run, it lists no changes (the exact layout may differ a little).
5. **Change one setting and apply only that.** Open `terraform/variables.tf` and change the `accent` of `staging` to `#2BB673`. Then:
   ```bash
   make up ENV=staging TOOL=puppet
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** Terraform changes `hosts/staging.env` only, not the instance. Puppet then reports a change on `config.json` and nothing else. Reload the page: the colour changed.
6. **Put the accent back** to `#F2A93B`, then `make up ENV=staging TOOL=puppet` and `make configure ENV=staging TOOL=puppet` again.

## Break it on purpose
1. Stop nginx by hand:
   ```bash
   make ssh ENV=staging TOOL=puppet
   ```
   ```bash
   sudo systemctl stop nginx
   ```
   Type `exit`. The page no longer loads.
2. Let Puppet repair it:
   ```bash
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** a change on `Service[nginx]`, and the page is back.

## What just happened
- Ansible ran tasks in the order you wrote them. Puppet got a description and worked out the order itself, from `require` links.
- In Ansible you say "install nginx". In Puppet you say "nginx is installed". The second run does nothing in both, but the way you think about it differs.
- Puppet needs an **agent** on the machine. `run.sh` copied the code over SSH and ran `puppet apply` there: **masterless**, so there was no server.
- The lab installs OpenVox, the community build of Puppet. The command is the same: `puppet`.
- Normally a server holds the code and each agent **pulls** it every 30 minutes. See the [reference](../puppet/README.md).
- Variables from Terraform reach Puppet as **facts** (`FACTER_*` in the script).

## In real life
- Puppet keeps large fleets of long-lived servers consistent: agents check in and undo drift without anyone running anything.
- Teams write rules once ("all web servers have this config") and Puppet applies them to hundreds of machines.
- The code is reviewed in Git and tested before it reaches the server.
- This lab runs it once by hand. Step 13 will make it run on a schedule, as real agents do.
- Words to know: **catalog** (the compiled list of resources), **fact**, **module**, **manifest**.

## Clean up
```bash
make down ENV=staging TOOL=puppet
```
**You should see:** `Destroy complete!`

## Check yourself
1. What is the difference between "push" and "pull"?
2. Why does the order of blocks in `init.pp` not matter?
3. What is a fact?

<details><summary>Answers</summary>

1. Push: you run the tool and it reaches the machine. Pull: an agent on the machine fetches and applies its own configuration.
2. Puppet builds a graph from `require` and `notify`. Only those links decide the order.
3. A value about the machine or the deployment (OS, IP, environment) that code can read.
</details>

Next: [03 Chef](03-chef.md).
