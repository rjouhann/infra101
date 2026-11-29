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
   **You should see:** `Waiting for SSH on <ip> ...`, the Cinc client installing, then a run ending with the number of resources updated. The first run says about `6/6`: the nginx reload they trigger counts as one extra update.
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
   **You should see:** `0/5 resources updated` (5, not 6: no reload is triggered). That is idempotence.
5. **Change the colour without Terraform.** Edit `LAB_ACCENT` in `hosts/staging.env`, for example to `#2BB673`. Then:
   ```bash
   make configure ENV=staging TOOL=chef
   ```
   **You should see:** only `template[config.json]` reports an update. Reload the page: new colour.
6. **Undo it.** Run `make up ENV=staging TOOL=chef` so Terraform rewrites `hosts/staging.env`, then `make configure ENV=staging TOOL=chef`.

## Break it on purpose
1. In the recipe, change `mode '0644'` of `config.json` to `mode '0600'`, then run `make configure ENV=staging TOOL=chef`.
   **You should see:** the template updated. Reload the page: the footer is gone (nginx cannot read the file).
2. Revert the edit and run `make configure ENV=staging TOOL=chef`. The footer returns.

## What just happened
- Puppet and Chef do the same job. **Puppet** declares resources and links and orders them itself. **Chef** runs Ruby **in the order written**.
- Chef code is a **recipe** in a **cookbook**. **Attributes** are the settings. `run.sh` overrides them with the values Terraform wrote.
- Chef also checks state before acting, so the second run changed nothing.
- The lab uses **local mode** (no Chef server, like masterless Puppet) and **Cinc**, the free build of the same code. The command is `cinc-client`.
- More in the [Chef reference](../chef/README.md).

## In real life
- Chef is used like Puppet, to keep long-lived fleets configured. Ruby covers odd cases. Teams pick by habit and skills.
- Cookbooks are tested in Git, then published to a server that clients pull from.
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
3. It triggers another resource (here an nginx reload) when this one changed.
</details>

Next: [04 Packer](04-packer.md).
