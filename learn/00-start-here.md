# Start here

This lab teaches infrastructure by doing. You deploy one small web page on AWS, again and again, each time with a
different tool. Same page, different tool: that is how you see what each tool is for.

## How the lab is organized

Three layers. Learn to see them and everything else falls into place.

| Layer | What it is | Who does it here |
|---|---|---|
| 1. AWS | The place where the machine lives (an EC2 virtual machine, a firewall, a disk). | AWS |
| 2. Terraform | Creates the machine, the firewall and the DNS name from code. Remembers what it built (its **state**). | `make up` |
| 3. A tool | Configures what runs on the machine: install nginx, put the page in place. Ansible, Puppet, Chef, Packer, Helm or Argo CD. | `make configure` |

`make deploy` runs layer 2, then layer 3. `make down` destroys everything layer 2 built.
Two environments exist: `staging` and `prod`. Walkthroughs use `staging` unless they say otherwise.

## One-time setup

Do this once. Each group of tools is needed from the step shown.

1. **Install the core tools** (needed from step 01).
   ```bash
   brew install hashicorp/tap/terraform ansible awscli
   ```
2. **Install the optional tools** when you reach the step that needs them.
   ```bash
   brew install packer                  # step 04
   brew install kubectl helm            # steps 05 and 06
   brew install conftest opa            # step 07
   brew install actionlint              # step 08 (optional)
   brew install opentofu                # step 11
   brew install --cask docker           # step 10 (then start Docker Desktop)
   ```
3. **Get three things ready** before you touch `local.mk`:
   - An AWS profile that can use EC2 in eu-north-1 (it is the region the lab uses).
   - An S3 bucket for Terraform's state: eu-north-1, versioned, private.
   - Your Cloudflare token, with Zone:Read and DNS:Edit on the zone. Terraform uses it to create the DNS name.
4. **Write your settings.** `local.mk` is git-ignored. `local.mk.example` explains each line.
   ```bash
   cp local.mk.example local.mk
   ```
   Open `local.mk` and set `AWS_PROFILE`, `TF_STATE_BUCKET` and `CLOUDFLARE_API_TOKEN`.
   For the token, any command that prints it works (the example file shows one).
5. **Initialize Terraform.** This connects it to your state bucket and creates the two workspaces.
   ```bash
   make init
   ```
   **You should see:** `Terraform has been successfully initialized!`, then a line saying the workspace
   `staging` is created, then `prod`. If a workspace already exists, that is fine.

DNS names are `<env>.demo.rjouhann.net` (variable `domain` in `terraform/variables.tf`). If your zone is another
domain, set it in `local.mk` with this line (make reads that file and exports the variable to Terraform):
```make
export TF_VAR_domain = example.com
```
or change the default once.

## How to read a walkthrough

Every walkthrough has the same parts, in the same order:

- **Header:** what you learn, time, cost, what it creates in AWS.
- **Before you start:** what must already be done.
- **Steps:** numbered. Run each command in its own block. Compare with **You should see**.
- **Break it on purpose:** a small experiment, and how to undo it.
- **What just happened:** the ideas, compared with the previous tool.
- **In real life:** how teams use it at scale.
- **Clean up:** always run it.
- **Check yourself:** three questions.

Run the commands from the repo root. If output differs a little (times, IDs, IPs), that is normal.

## The order

| Step | Walkthrough | Creates a machine? |
|---|---|---|
| 01 | [Ansible](01-ansible.md): push over SSH | Yes |
| 02 | [Puppet](02-puppet.md): declare the state | Yes |
| 03 | [Chef](03-chef.md): Ruby recipes | Yes |
| 04 | [Packer](04-packer.md): bake an image | Yes |
| 05 | [Helm](05-helm.md): containers on Kubernetes | Yes |
| 06 | [Argo CD](06-argocd.md): GitOps | Yes |
| 07 | [Policy as code](07-policy.md) | No, plan only |
| 08 | [CI](08-ci.md) | No, plan only |
| 09 | [Drift](09-drift.md) | Yes (staging) |
| 10 | [Vault](10-vault.md) | No (Docker locally) |
| 11 | [OpenTofu](11-opentofu.md) | No, plan only |
| 12 | [Pipeline: Packer, Terraform, Ansible](12-pipeline.md) | Scenario, being written |
| 13 | [Puppet agent on a schedule](13-puppet-agent.md) | Scenario, being written |
| 14 | [Day 2: patch, rotate a key, scale to two](14-day-2.md) | Scenario, being written |

Steps 01 to 11 are the guided path. Steps 12 to 14 are scenarios that chain what you learned.

## Cost and cleanup

> **Always run `make down` when you finish a step.** A running machine costs money, a destroyed one costs nothing.
> Use the same `TOOL` for `down` as for `deploy`.

- t3.micro (Ansible, Puppet, Chef, Packer) costs roughly one US cent per hour. t3.small (Helm, Argo CD) roughly two.
- Baked images (step 04) keep costing a little until you run `make image-clean`.
- Check that nothing is left. Set your profile first, then list instances that carry the lab's tag:
  ```bash
  export AWS_PROFILE=<your profile>
  aws ec2 describe-instances --region eu-north-1 \
    --filters Name=tag:project,Values=terraform-ansible-demo Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name]' --output table
  ```
  **You should see:** an empty table, or no output. Any row is a machine still running: destroy it.
- Check for leftover images:
  ```bash
  aws ec2 describe-images --region eu-north-1 --owners self --filters Name=tag:role,Values=web-image \
    --query 'Images[].ImageId' --output text
  ```

## Glossary

| Term | Meaning |
|---|---|
| **Idempotent** | Running it twice gives the same result as once. The second run changes nothing. |
| **Desired state** | You describe how things should be, the tool works out what to do. |
| **Push** | You run the tool and it reaches out to the machine (Ansible, Helm). |
| **Pull** | The machine asks for its configuration and applies it (Puppet and Chef agents, Argo CD). |
| **Agent** | A small program running on the machine that applies the configuration. |
| **Workspace** | A separate copy of Terraform state under one codebase. Here: `staging` and `prod`. |
| **State** | Terraform's record of what it built. Here it lives in your S3 bucket. |
| **Plan** | Terraform's preview of what it would change. Nothing is touched. |
| **Drift** | The real infrastructure no longer matches the code, for example after a click in the console. |
| **Golden image** | One tested machine image that every server starts from. |
| **Immutable** | You never change a running server: you build a new image and replace it. |
| **Container** | An app packed with everything it needs. It runs the same anywhere. |
| **Pod** | The smallest thing Kubernetes runs: one container, or a few that belong together. |
| **Chart** | A Helm package: templates plus default values for a Kubernetes app. |
| **GitOps** | The desired state lives in Git, and the cluster pulls it from there. |
| **Policy as code** | Rules written as files and checked automatically, for example on a plan. |
| **OIDC** | Lets a CI job prove who it is and get short-lived AWS credentials, with no stored key. |

Next: [01 Ansible](01-ansible.md).
