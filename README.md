# Infrastructure learning lab

> **Start here: [learn/00-start-here.md](learn/00-start-here.md)**, a guided path of walkthroughs you run yourself.

This is a personal learning lab for ramping up in infrastructure. It deploys one small web page on an AWS EC2
instance (Amazon Linux 2023, eu-north-1), provisioned by Terraform with its state in S3, and then configured or
deployed by the tool you pick: Ansible, Puppet, Chef, Packer, Helm or Argo CD. Around that single page you can
practise the habits that surround real infrastructure work: policy as code, CI plans on pull requests, drift
detection, secrets management, baked images and OpenTofu.

![How the lab works: make runs Terraform, which is checked by a conftest policy, keeps its state in S3, creates the EC2 instance and the Cloudflare record, then a configuration tool (Ansible, Puppet, Chef, Helm, Argo CD or a Packer image) sets up the instance; GitHub Actions runs plans and drift checks](docs/diagram.svg)

## Quick start

Prerequisites, installed once with Homebrew:

```bash
brew install hashicorp/tap/terraform ansible awscli   # required for the first run
brew install packer                                    # optional: baked images (TOOL=packer)
brew install conftest opa                              # optional: policy checks (make policy)
brew install kubectl helm                              # optional: inspecting the Helm and Argo CD clusters
brew install opentofu                                  # optional: BIN=tofu
brew install --cask docker                             # optional: local Vault (make vault-up)
```

You also need an AWS profile, an S3 bucket for the state (eu-north-1, versioned, private) and a Cloudflare API token
(see **Settings**). Puppet, Chef, Helm and Argo CD run their tools on the instance, so nothing else is installed
locally for them.

```bash
cp local.mk.example local.mk     # then fill it in
make init                        # once: configures the S3 backend and creates the staging and prod workspaces
make deploy ENV=staging          # Terraform apply, then Ansible
make url ENV=staging             # prints http://staging.demo.rjouhann.net
make down ENV=staging            # destroy it when you are done
```

## Learning path

Each step reuses the same page, so you can compare what each tool does differently. Times are rough: they include
the instance boot and are shorter on later runs. Costs are for the instance only, while it runs.
Each walkthrough is the guided path; the tool README is the reference.

| Step | Walkthrough | Reference | Idea it teaches | Command | Instance, disk | Time to run |
|---|---|---|---|---|---|---|
| 1 | [Ansible](learn/01-ansible.md) | [ansible/](ansible/README.md) | Push: run tasks over SSH, agentless | `make deploy ENV=staging` | t3.micro, 8 GB | 3 to 5 min |
| 2 | [Puppet](learn/02-puppet.md) | [puppet/](puppet/README.md) | Declarative state, pull model (run masterless here) | `make deploy ENV=staging TOOL=puppet` | t3.micro, 8 GB | 4 to 6 min |
| 3 | [Chef](learn/03-chef.md) | [chef/](chef/README.md) | Ruby recipes, run in order, local mode | `make deploy ENV=staging TOOL=chef` | t3.micro, 8 GB | 4 to 6 min |
| 4 | [Packer](learn/04-packer.md) | [packer/](packer/README.md) | Baked images, immutable servers | `make image`, then `make deploy ENV=staging TOOL=packer` | t3.micro, 8 GB (plus a small AMI snapshot) | 3 to 5 min to bake, 2 min to deploy |
| 5 | [Helm](learn/05-helm.md) | [helm/](helm/README.md) | Containers, Kubernetes on k3s, charts and releases | `make deploy ENV=staging TOOL=helm` | t3.small, 20 GB | 5 to 8 min |
| 6 | [Argo CD](learn/06-argocd.md) | [argocd/](argocd/README.md) | GitOps: the cluster pulls its state from Git | `make deploy ENV=staging TOOL=argocd` | t3.small, 20 GB | 6 to 10 min |
| 7 | [Policy as code](learn/07-policy.md) | [policy/](policy/README.md) | Rules checked on the plan before anything is created | `make policy ENV=staging` | none (plan only) | under 1 min |
| 8 | [CI plans on PRs](learn/08-ci.md) | [docs/ci.md](docs/ci.md) | Review the plan with the code, OIDC instead of stored keys | open a pull request | none (plan only) | 1 to 3 min |
| 9 | [Drift](learn/09-drift.md) | [docs/ci.md](docs/ci.md#drift-driftyml) | Detect real infrastructure that no longer matches the code | `make drift ENV=staging` | none (plan only) | under 1 min |
| 10 | [Vault](learn/10-vault.md) | [vault/](vault/README.md) | Secrets fetched when needed, not kept in files | `make vault-up`, then `make plan ENV=prod SECRETS=vault` | none (Docker locally) | 1 min |
| 11 | [OpenTofu](learn/11-opentofu.md) | [docs/opentofu.md](docs/opentofu.md) | The open-source Terraform fork, same code | `make init BIN=tofu`, then `make plan BIN=tofu` | none (plan only) | 1 min |
| 12 | [Pipeline: Packer, Terraform, Ansible](learn/12-pipeline.md) | | Chain the tools: Packer bakes, Terraform provisions, Ansible finishes | see the walkthrough | | |
| 13 | [Puppet agent on a schedule](learn/13-puppet-agent.md) | | Pull model for real: a timer on the server re-runs Puppet every 2 minutes and undoes hand edits | `make puppet-agent ENV=staging` | t3.micro, 8 GB | 15 min |
| 14 | [Day 2: patch, rotate a key, scale to two](learn/14-day-2.md) | | Day 2: scale to two servers, patch them one at a time, rotate the SSH key without lockout | `make deploy ENV=staging COUNT=2`, `make patch`, `make rotate-key` | 2 x t3.micro, 8 GB | 25 min |

Steps 1 to 6 create a real instance: run `make down` for the same `ENV` and `TOOL` when you are done. Steps 7 to 11
only plan, so they cost nothing, but they need an environment that already exists to compare against (drift) or at
least initialised state. Steps 12 to 14 are scenarios that chain what the first eleven teach.

## Which tool when

| | Model | Language | Agent on the server? | Typical use | Who uses it today |
|---|---|---|---|---|---|
| Ansible | Push over SSH | YAML playbooks | No | Configure servers, run one-off tasks, glue between systems | Very common, from small teams to large enterprises |
| Puppet | Pull (agent asks a server), or `puppet apply` | Puppet DSL (declarative) | Yes, normally | Keep large fleets of long-lived servers consistent | Long-established in large estates |
| Chef | Pull (client asks a server), or local mode | Ruby recipes | Yes, normally | Same job as Puppet, with full Ruby available | Long-established in large estates |
| Packer | Bake an image before any server exists | HCL | No | Golden images (AMIs) for immutable servers | Common in teams that replace servers instead of patching them |
| Helm | Push a packaged release to Kubernetes | YAML templates plus values | No | Install and upgrade apps on Kubernetes, with history and rollback | The standard way to package Kubernetes apps |
| Argo CD | GitOps: the cluster pulls from Git | YAML (often Helm charts) | Yes, runs inside the cluster | Continuous delivery to Kubernetes, with drift correction | Widely adopted in Kubernetes teams |

Terraform creates the infrastructure (servers, networks, DNS); the tools above decide what runs on it. They are
complements, not rivals.

## Real life vs this lab

The lab keeps things small on purpose. Here is what changes at a real company.

| This lab | Real teams |
|---|---|
| One VM per environment | Fleets and autoscaling groups behind a load balancer |
| One tool per instance | Chained tools: Packer bakes, Terraform provisions, Ansible or Helm finish |
| Puppet and Chef run masterless, pushed by you | A server with agents that check in every 30 minutes |
| k3s, one Kubernetes node | Managed clusters: EKS, GKE or AKS |
| Vault in dev mode, static secrets | HA Vault with dynamic, short-lived secrets |
| A plan in CI | Plan, approval, then apply, with a change ticket (ServiceNow, Jira) |
| No monitoring | Metrics, logs, alerts and an on-call rota |
| The first deploy only | Mostly day-2 work: patching, rotation, scaling, incidents |
| HTTP | HTTPS with certificates that renew automatically |
| One AWS account | Many accounts and a landing zone |

**Where orchestration sits.** Each tool does one job well. In real life something has to tie them together: run
the bake, then the provisioning, then the configuration, in the right order. It also holds the approvals (who says
yes before an apply), the schedules (patch every Tuesday, check drift every morning) and the day-2 jobs (rotate a key,
scale up before a sale). That coordinating layer is called orchestration. It does not replace the tools above: it
calls them, records what ran and who approved it, and retries when a step fails.

## Environments

Environments are Terraform workspaces: `staging` and `prod`. Each has its own state in S3, SSH key, security group,
instance and Ansible inventory. Per-environment settings (such as the page accent colour) are in
`locals.environments` in `terraform/variables.tf`. The `default` workspace is refused.

## Choosing the tool (`TOOL`)

`TOOL` chooses what configures the instance: `ansible` (default), `puppet`, `chef`, `helm`, `argocd` or `packer`.
The page is the same static file in `app/index.html`; each tool only writes `config.json` next to it (environment,
hostname, instance id and type, region, accent, tool), and the footer shows it.

```bash
make deploy ENV=staging TOOL=puppet
```

One tool per instance: the tool name goes into `user_data`, so switching `TOOL` on an existing environment replaces
the instance. Use the same `TOOL` for `plan` and `down` as for `up`, otherwise Terraform sees a different instance.
The size follows the tool (`local.tools` in `terraform/variables.tf`):

| Tool | Instance | Root volume | Extra port |
|---|---|---|---|
| ansible, puppet, chef, packer | t3.micro | 8 GB | none |
| helm, argocd | t3.small | 20 GB | 6443 (Kubernetes API, your IP only) |

Terraform also writes `hosts/<env>.env` (git-ignored) with shell variables for the tools other than Ansible (host IP,
SSH user and key, environment, hostname, accent, instance id and type, region, tool, deploy time). `make configure`
runs `ansible-playbook` for Ansible, does nothing for Packer (the image is already baked), and runs `<tool>/run.sh <env>`
for the others.

## Access

- HTTP (80) is open to everyone.
- SSH (22) is open only to your current public IP (`/32`, detected from `checkip.amazonaws.com` at each plan).
- The Kubernetes API (6443, Helm and Argo CD only) is open only to your current IP as well.
- Nothing else is allowed in. Override the source with `-var 'allowed_cidrs=["1.2.3.4/32"]'`. If your IP changes,
  run `make up` again: only the security group changes.

## DNS

Terraform creates `<env>.demo.rjouhann.net` in Cloudflare (one A record per instance when `COUNT` is above 1): an A record, DNS only, TTL 60, pointing at the instance.
It is not proxied on purpose: Cloudflare's proxy would connect from its own IPs, which the security group refuses.

## Settings

Settings live in `local.mk` (git-ignored; copy `local.mk.example`): the AWS profile, the state bucket and the
Cloudflare API token. The Makefile exports `AWS_PROFILE` and `CLOUDFLARE_API_TOKEN`, and the tools inherit them.

- AWS: the profile needs EC2 in eu-north-1 (instances, security groups, key pairs, the default VPC) and read and
  write on the state bucket. Resources are tagged `project=terraform-ansible-demo`.
- Cloudflare: the token needs Zone:Read and DNS:Edit on the zone.
- With `SECRETS=vault` the token is read from the local dev Vault instead (see [vault](vault/README.md)).

## State

State is remote, in an S3 bucket you create once (eu-north-1, versioned, private), with S3 lockfile locking
(Terraform 1.10 or newer). `make init` passes the bucket name from `local.mk`. The key layout is:

- Terraform: `terraform-ansible-demo/env/<env>/terraform-ansible-demo/terraform.tfstate`
- OpenTofu (`BIN=tofu`): the same under `terraform-ansible-demo/tofu-env/`, so the two tools never share state.

A CI runner can stay in the default workspace and set `environment`, `deployment`, `ssh_public_key` and
`write_local_files=false` instead (see `terraform/variables.tf`). The generated private key is also stored in the
state (private, encrypted bucket): fine for a lab, not for real use.

## Make targets

Run everything as `make <target>`, with variables after it.

| Target | What it does |
|---|---|
| `init` | Configure the S3 backend and create the `staging` and `prod` workspaces |
| `plan` | `terraform plan` for `ENV` |
| `up` | `terraform apply` for `ENV` (creates or changes the infrastructure) |
| `configure` | Run the tool's configuration step on the existing instance |
| `deploy` | `up`, then `configure` |
| `url` | Print the page URL |
| `ssh` | Open a shell on the instance, using `hosts/<env>.env` |
| `down` | Destroy `ENV` |
| `policy` | Plan, then check the plan against `policy/*.rego` with conftest |
| `drift` | Plan only: reports no drift, drift or an error |
| `image` | Bake the AMI used by `TOOL=packer` |
| `image-clean` | Deregister every baked AMI and delete its snapshots (asks first) |
| `puppet-agent` | Install a systemd timer on the instance that re-runs `puppet apply` every 2 minutes (`TOOL=puppet`) |
| `patch` | Ansible: apply security updates one server at a time, reboot only if needed (`TOOL=ansible`) |
| `rotate-key` | Ansible: replace the SSH key on every server of `ENV`, removing the old one last (`TOOL=ansible`) |
| `vault-up` | Start a local dev Vault in Docker and write the lab's secrets |
| `vault-down` | Stop Vault and forget everything |

Variables:

| Variable | Values | Default |
|---|---|---|
| `ENV` | `staging` or `prod` | `staging` |
| `TOOL` | `ansible`, `puppet`, `chef`, `helm`, `argocd`, `packer` | `ansible` |
| `BIN` | `terraform` or `tofu` | `terraform` |
| `SECRETS` | `local` (token from `local.mk`) or `vault` | `local` |
| `COUNT` | Number of servers, 1 to 3, `TOOL=ansible` only. Give the same `COUNT` to `plan` and `up`; `down` does not need it | `1` |
| `ARGOCD_REPO` | `local` serves a snapshot of this folder to Argo CD instead of GitHub | unset (GitHub) |
| `YES` | `1` skips the question in `image-clean` | unset |

## Clean up

Instances cost money while they run, and each one needs its own `TOOL` to be destroyed correctly:

```bash
make down ENV=staging TOOL=ansible    # use the TOOL you deployed with
make down ENV=prod TOOL=ansible      # no COUNT needed: down removes every server in the state
rm -f terraform/keys/<env>-rotated.pem   # after step 14, for the env you used
make image-clean                      # baked AMIs and their snapshots (small monthly cost while they exist)
make vault-down                       # local Vault, if you started it
```

The Free Tier covers 750 t3.micro hours a month in total, so two environments running all month use it twice over,
and t3.small (Helm and Argo CD) is not covered. Destroy environments when you are done.

## Files

| Path | What |
|---|---|
| `learn/` | The walkthroughs: start with `00-start-here.md` |
| `local.mk.example` | Settings to copy into `local.mk`: AWS profile, state bucket, Cloudflare token |
| `Makefile` | All the targets and variables above |
| `docs/` | `diagram.svg` (the diagram above), `ci.md` (GitHub Actions) and `opentofu.md` |
| `terraform/` | Default VPC, security group, key pair, instance, Cloudflare record; writes `keys/<env>.pem`, `ansible/inventory/<env>.ini` and `hosts/<env>.env` |
| `app/index.html` | The page, with a small snake game; reads `config.json` |
| `ansible/` | `site.yml` and the `webserver` role: nginx, the page and `config.json`; see its [README](ansible/README.md) |
| `puppet/`, `chef/` | Masterless Puppet (OpenVox) and local-mode Chef (Cinc), each with a `run.sh` and a README |
| `packer/` | `web.pkr.hcl`: bakes the AMI used by `TOOL=packer` |
| `helm/`, `argocd/` | The `hello` chart, k3s install and `run.sh` for each; Argo CD pulls the same chart from Git |
| `policy/` | Rego rules, their tests and `check.sh` (conftest on the plan) |
| `vault/` | Dev Vault in Docker (`compose.yml`) and `seed.sh` |
| `opentofu/` | `tofu.sh`: lock-file swap for `BIN=tofu` |
| `lib/` | Shared shell code (k3s install) |
| `hosts/` | Generated `<env>.env` files (git-ignored) |
