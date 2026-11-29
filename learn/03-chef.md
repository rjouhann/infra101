# 03. Chef: recipes written in Ruby, run in order

> **You will learn:** how Chef differs from Puppet (ordered Ruby recipes, not a dependency graph) while doing the same job.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record

## Before you start
- Step [02 Puppet](02-puppet.md) done, and `make down` run for it.
- Nothing to install locally. Reference: [chef/README.md](../chef/README.md).

## Steps
1. **Deploy with Chef.**
   ```bash
   make deploy ENV=staging TOOL=chef
   ```
   **You should see:** `Waiting for SSH on <ip> ...`, the Cinc client installing, then a run that ends with the number of resources updated (the first run updates all of them, and says something like `6/6`: the nginx reload they trigger counts as one extra update).
2. **Open the page.**
   ```bash
   make url ENV=staging TOOL=chef
   ```
   **You should see:** the same page. The footer says `chef`.
3. **Read the recipe.** It is plain Ruby.
   ```bash
   cat chef/cookbooks/webserver/recipes/default.rb
   ```
   **You should see:** `package`, `remote_file`, `template`, `service`, in that order.
4. **Run it again.**
   ```bash
   make configure ENV=staging TOOL=chef
   ```
   **You should see:** a last line saying `0/5 resources updated` (5, not 6, because no reload is triggered). That is idempotence.
5. **Change the colour without Terraform.** Edit `LAB_ACCENT` in `hosts/staging.env`, for example to `#2BB673`. Then:
   ```bash
   make configure ENV=staging TOOL=chef
   ```
   **You should see:** only `template[config.json]` reports an update. Reload the page: new colour.
6. **Undo it.** Run `make up ENV=staging TOOL=chef` to let Terraform rewrite `hosts/staging.env`, then `make configure ENV=staging TOOL=chef`.

## Break it on purpose
1. Edit the recipe: change `mode '0644'` of `config.json` to `mode '0600'`, run `make configure ENV=staging TOOL=chef`.
   **You should see:** the template is updated. Reload the page: the footer is gone (nginx cannot read the file).
2. Revert the edit and run `make configure ENV=staging TOOL=chef` again. The footer returns.

## What just happened
- Puppet and Chef do the same job. They differ in how you write it.
- **Puppet** is declarative: you list resources and links, Puppet orders them. **Chef** is Ruby run **in the order written**: step 1, then 2, then 3.
- Chef code is a **recipe** inside a **cookbook**. **Attributes** are the settings. `run.sh` overrides them with the values Terraform wrote.
- Chef also checks the state before acting, so the second run changed nothing.
- Chef's normal setup is a client that talks to a Chef server. This lab uses **local mode**: no server, same idea as masterless Puppet.
- The lab installs **Cinc**, the free build of the same open-source code. The command is `cinc-client`.
- Full ideas: [Chef reference](../chef/README.md).

## In real life
- Chef is used like Puppet: to keep long-lived fleets configured. Ruby gives you a full language for odd cases.
- Teams pick between Puppet and Chef mostly by habit and skills: do they prefer a declarative language or Ruby?
- Cookbooks are tested before use, in Git, then published to a server that clients pull from.
- Newer teams often skip both and bake images (step 04) or use containers (step 05).
- Words to know: **run list**, **node**, **cookbook**, **resource**.

## Clean up
```bash
make down ENV=staging TOOL=chef
```
**You should see:** `Destroy complete!`

## Check yourself
1. What is the main difference between a Chef recipe and a Puppet manifest?
2. What is local mode?
3. What does `notifies` do?

<details><summary>Answers</summary>

1. A recipe runs in the order written. A manifest declares resources and links, and Puppet works out the order.
2. Chef runs on the machine with its cookbooks beside it, with no Chef server.
3. It triggers another resource (here a reload of nginx) when this one changed.
</details>

Next: [04 Packer](04-packer.md).
