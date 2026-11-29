# 02. Puppet: declare the state, let the tool decide

> **You will learn:** the difference between running commands in order (Ansible) and declaring a desired state (Puppet).
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record

## Before you start
- Step [01 Ansible](01-ansible.md) done, and `make down` run for it.
- Nothing to install locally: the script installs Puppet on the instance.
- Reference: [puppet/README.md](../puppet/README.md).

## Steps
1. **Deploy with Puppet.** `TOOL=puppet` tells Terraform and the Makefile which tool to use.
   ```bash
   make deploy ENV=staging TOOL=puppet
   ```
   **You should see:** `puppet: waiting for SSH on <ip>`, a long agent install, then a Puppet summary listing the changes.
2. **Open the page.**
   ```bash
   make url ENV=staging TOOL=puppet
   ```
   **You should see:** the same page. The footer says `puppet`.
3. **Read the code.**
   ```bash
   cat puppet/modules/webserver/manifests/init.pp
   ```
   **You should see:** four blocks: `package`, two `file`, and `service`. Each says what must be true, not how.
4. **Run it again.**
   ```bash
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** a short summary with no changes (the layout may differ a little).
5. **Change one setting.** In `terraform/variables.tf`, change the `accent` of `staging` to `#2BB673`. Then:
   ```bash
   make up ENV=staging TOOL=puppet
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** Terraform changes only `hosts/staging.env`, not the instance. Puppet reports a change on `config.json` and nothing else. Reload the page: new colour.
6. **Put the accent back** to `#F2A93B`, then run the same two commands again.

## Break it on purpose
1. Stop nginx by hand, then `exit`. The page stops loading.
   ```bash
   make ssh ENV=staging TOOL=puppet
   ```
   ```bash
   sudo systemctl stop nginx
   ```
2. Let Puppet repair it:
   ```bash
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** a change on `Service[nginx]`, and the page is back.

## What just happened
- Ansible ran tasks in the order you wrote. Puppet got a description and worked out the order from `require` links.
- Ansible says "install nginx". Puppet says "nginx is installed".
- `run.sh` copied the code over SSH and ran `puppet apply` on the instance: **masterless**, no server. The lab installs OpenVox, the community build. The command is still `puppet`.
- Normally a server holds the code and each agent **pulls** it every 30 minutes. See the [reference](../puppet/README.md).
- Terraform's variables reach Puppet as **facts** (`FACTER_*` in the script).

## In real life
- Puppet keeps large fleets of long-lived servers consistent: agents check in and undo drift without anyone running anything.
- Code is reviewed in Git and tested before it reaches a server.
- Here you run it by hand. Step 13 runs it on a schedule, as real agents do.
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
2. Puppet builds a graph from `require` and `notify`. Only those links set the order.
3. A value about the machine or deployment (OS, IP, environment) that code can read.
</details>

Next: [03 Chef](03-chef.md).
