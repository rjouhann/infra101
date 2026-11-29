# Infrastructure learning lab

> **Start here: [learn/00-start-here.md](learn/00-start-here.md)**, a guided path of walkthroughs you run yourself.

A personal lab for learning infrastructure. It deploys one small web page on an AWS EC2 instance (Amazon Linux 2023,
eu-north-1). Terraform creates the instance and keeps its state in S3. Then the tool you pick configures it:
Ansible, Puppet, Chef, Packer, Helm or Argo CD. Around that page you practise policy as code, CI plans, drift
detection, secrets, baked images and OpenTofu.

![How the lab works: make runs Terraform, which is checked by a conftest policy, keeps its state in S3, creates the EC2 instance and the Cloudflare record, then a configuration tool (Ansible, Puppet, Chef, Helm, Argo CD or a Packer image) sets up the instance; GitHub Actions runs plans and drift checks](docs/diagram.svg)

## Quick start

Install the tools once:

```bash
brew install hashicorp/tap/terraform ansible awscli   # required
brew install packer                                    # optional: TOOL=packer
brew install conftest opa                              # optional: make policy
brew install kubectl helm                              # optional: Helm and Argo CD clusters
brew install opentofu                                  # optional: BIN=tofu
brew install --cask docker                             # optional: local Vault
```

You also need an AWS profile, an S3 state bucket (eu-north-1, versioned, private) and a Cloudflare API token
(see [Settings](#settings)). Puppet, Chef, Helm and Argo CD run on the instance, so nothing else is installed locally.

```bash
cp local.mk.example local.mk     # then fill it in
make init                        # once: S3 backend, staging and prod workspaces
make deploy ENV=staging          # Terraform apply, then Ansible
make url ENV=staging             # prints http://staging.demo.rjouhann.net
make down ENV=staging            # destroy it when you are done
```

## Learning path

Each step reuses the same page. Each walkthrough is the guided path, the reference is the tool's README. Times are
rough and include the instance boot. Costs are for the instance only, while it runs.

| Step | Walkthrough | Reference | Idea | Command | Instance, disk | Time |
|---|---|---|---|---|---|---|
| 1 | [Ansible](learn/01-ansible.md) | [ansible/](ansible/README.md) | Push: tasks over SSH, agentless | `make deploy ENV=staging` | t3.micro, 8 GB | 3 to 5 min |
| 2 | [Puppet](learn/02-puppet.md) | [puppet/](puppet/README.md) | Declarative state, pull model (masterless here) | `make deploy ENV=staging TOOL=puppet` | t3.micro, 8 GB | 4 to 6 min |
| 3 | [Chef](learn/03-chef.md) | [chef/](chef/README.md) | Ruby recipes, run in order, local mode | `make deploy ENV=staging TOOL=chef` | t3.micro, 8 GB | 4 to 6 min |
| 4 | [Packer](learn/04-packer.md) | [packer/](packer/README.md) | Baked images, immutable servers | `make image`, then `make deploy ENV=staging TOOL=packer` | t3.micro, 8 GB (plus a small AMI snapshot) | 3 to 5 min to bake, 2 to deploy |
| 5 | [Helm](learn/05-helm.md) | [helm/](helm/README.md) | Containers, k3s, charts and releases | `make deploy ENV=staging TOOL=helm` | t3.small, 20 GB | 5 to 8 min |
| 6 | [Argo CD](learn/06-argocd.md) | [argocd/](argocd/README.md) | GitOps: the cluster pulls from Git | `make deploy ENV=staging TOOL=argocd` | t3.small, 20 GB | 6 to 10 min |
| 7 | [Policy as code](learn/07-policy.md) | [policy/](policy/README.md) | Rules checked on the plan | `make policy ENV=staging` | none (plan only) | under 1 min |
| 8 | [CI plans on PRs](learn/08-ci.md) | [docs/ci.md](docs/ci.md) | Review the plan with the code, OIDC instead of stored keys | open a pull request | none (plan only) | 1 to 3 min |
| 9 | [Drift](learn/09-drift.md) | [docs/ci.md](docs/ci.md#drift-driftyml) | Detect infrastructure that no longer matches the code | `make drift ENV=staging` | none (plan only) | under 1 min |
| 10 | [Vault](learn/10-vault.md) | [vault/](vault/README.md) | Fetch secrets when needed, not from files | `make vault-up`, then `make plan ENV=prod SECRETS=vault` | none (Docker locally) | 1 min |
| 11 | [OpenTofu](learn/11-opentofu.md) | [docs/opentofu.md](docs/opentofu.md) | The open-source Terraform fork, same code | `make init BIN=tofu`, then `make plan BIN=tofu` | none (plan only) | 1 min |
| 12 | [Pipeline: Packer, Terraform, Ansible](learn/12-pipeline.md) | | Chain the tools: bake, provision, finish | see the walkthrough | | |
| 13 | [Puppet agent on a schedule](learn/13-puppet-agent.md) | | Pull for real: a timer re-runs Puppet every 2 minutes and undoes hand edits | `make puppet-agent ENV=staging` | t3.micro, 8 GB | 15 min |
| 14 | [Day 2: patch, rotate a key, scale to two](learn/14-day-2.md) | | Scale to two servers, patch one at a time, rotate the SSH key without lockout | `make deploy ENV=staging COUNT=2`, `make patch`, `make rotate-key` | 2 x t3.micro, 8 GB | 25 min |

Steps 1 to 6 create a real instance: run `make down` with the same `ENV` and `TOOL` when done. Steps 7 to 11 only
plan, so they are free, but drift needs an existing environment and the others need initialised state. Steps 12
to 14 chain what the first eleven teach.

## Which tool when

Terraform creates the infrastructure (servers, networks, DNS). The other tools decide what runs on it. Push tools
(Ansible, Helm) reach out from your laptop. Pull tools (Puppet, Chef agents, Argo CD) fetch their own state. Packer
bakes the image before any server exists. They complement each other.

## Real life vs this lab

| This lab | Real teams |
|---|---|
| One VM per environment | Fleets and autoscaling groups behind a load balancer |
| One tool per instance | Chained tools: Packer bakes, Terraform provisions, Ansible or Helm finish |
| Masterless Puppet and Chef, pushed by you | A server, with agents checking in every 30 minutes |
| k3s, one node | Managed clusters: EKS, GKE, AKS |
| Vault in dev mode, static secrets | HA Vault, dynamic short-lived secrets |
| A plan in CI | Plan, approval, then apply, with a change ticket (ServiceNow, Jira) |
| No monitoring | Metrics, logs, alerts, an on-call rota |
| The first deploy only | Mostly day-2 work: patching, rotation, scaling, incidents |
| HTTP | HTTPS with auto-renewing certificates |
| One AWS account | Many accounts and a landing zone |

**Orchestration.** Each tool does one job. In real life a layer above ties them together: it runs bake, provision
and configure in order, holds the approvals, runs the schedules (patch every Tuesday, drift check every morning)
and the day-2 jobs. That layer is called orchestration. It does not replace the tools: it calls them, records what
ran and who approved it, and retries failed steps.

## Environments

Environments are Terraform workspaces: `staging` and `prod`. Each has its own state in S3, SSH key, security group,
instance and Ansible inventory. Per-environment settings (such as the accent colour) are in `locals.environments`
in `terraform/variables.tf`. The `default` workspace is refused.

## Choosing the tool (`TOOL`)

`TOOL` is what configures the instance: `ansible` (default), `puppet`, `chef`, `helm`, `argocd` or `packer`. The
page is the same static file, `app/index.html`. Each tool writes a `config.json` next to it (environment, hostname,
instance id and type, region, accent, tool), and the page footer shows it.

```bash
make deploy ENV=staging TOOL=puppet
```

One tool per instance. The tool name goes into `user_data`, so switching `TOOL` on an existing environment replaces
the instance. Use the same `TOOL` for `plan` and `down` as for `up`. The size follows the tool (`local.tools` in
`terraform/variables.tf`):

| Tool | Instance | Root volume | Extra port |
|---|---|---|---|
| ansible, puppet, chef, packer | t3.micro | 8 GB | none |
| helm, argocd | t3.small | 20 GB | 6443 (Kubernetes API, your IP only) |

Terraform also writes `hosts/<env>.env` (git-ignored) for the non-Ansible tools: host IP, SSH user and key,
environment, hostname, accent, instance id and type, region, tool, deploy time. `make configure` runs
`ansible-playbook` for Ansible, does nothing for Packer (the image is baked) and runs `<tool>/run.sh <env>` for the
rest.

## Access and DNS

- HTTP (80) is open to everyone. SSH (22) and the Kubernetes API (6443, Helm and Argo CD only) are open to your
  current public IP only (`/32`, from `checkip.amazonaws.com` at each plan). Nothing else gets in.
- Override with `-var 'allowed_cidrs=["1.2.3.4/32"]'`. If your IP changes, run `make up`: only the security group
  changes.
- Terraform creates `<env>.demo.rjouhann.net` in Cloudflare: an A record per instance, DNS only, TTL 60. It is not
  proxied: Cloudflare's proxy would connect from IPs the security group refuses.

## Settings

Settings live in `local.mk` (git-ignored, copy `local.mk.example`): the AWS profile, the state bucket and the
Cloudflare token. The Makefile exports `AWS_PROFILE` and `CLOUDFLARE_API_TOKEN` to the tools.

- AWS: the profile needs EC2 in eu-north-1 (instances, security groups, key pairs, default VPC) and read and write
  on the state bucket. Resources are tagged `project=terraform-ansible-demo`.
- Cloudflare: the token needs Zone:Read and DNS:Edit on the zone.
- With `SECRETS=vault` the token comes from the local dev Vault (see [vault](vault/README.md)).

## State

State is remote, in an S3 bucket you create once (eu-north-1, versioned, private), with S3 lockfile locking
(Terraform 1.10 or newer). `make init` passes the bucket name from `local.mk`. Keys:

- Terraform: `terraform-ansible-demo/env/<env>/terraform-ansible-demo/terraform.tfstate`
- OpenTofu (`BIN=tofu`): the same under `terraform-ansible-demo/tofu-env/`, so the tools never share state.

A CI runner can stay in the default workspace and set `environment`, `deployment`, `ssh_public_key` and
`write_local_files=false` instead (see `terraform/variables.tf`). The generated private key is also in the state
(private, encrypted bucket): fine for a lab, not for real use.

## Make targets

Run `make <target>` with variables after it.

| Target | What it does |
|---|---|
| `init` | Configure the S3 backend, create the `staging` and `prod` workspaces |
| `plan` | `terraform plan` for `ENV` |
| `up` | `terraform apply` for `ENV` |
| `configure` | Run the tool's configuration step on the existing instance |
| `deploy` | `up`, then `configure` |
| `url` | Print the page URL |
| `ssh` | Open a shell on the instance, using `hosts/<env>.env` |
| `down` | Destroy `ENV` |
| `policy` | Plan, then check the plan against `policy/*.rego` with conftest |
| `drift` | Plan only: no drift, drift or error |
| `image` | Bake the AMI used by `TOOL=packer` |
| `image-clean` | Deregister every baked AMI and delete its snapshots (asks first) |
| `puppet-agent` | Install a systemd timer that re-runs `puppet apply` every 2 minutes (`TOOL=puppet`) |
| `patch` | Ansible: apply security updates one server at a time, reboot only if needed |
| `rotate-key` | Ansible: replace the SSH key on every server of `ENV`, removing the old one last |
| `vault-up` | Start a local dev Vault in Docker and write the lab's secrets |
| `vault-down` | Stop Vault and forget everything |

| Variable | Values | Default |
|---|---|---|
| `ENV` | `staging` or `prod` | `staging` |
| `TOOL` | `ansible`, `puppet`, `chef`, `helm`, `argocd`, `packer` | `ansible` |
| `BIN` | `terraform` or `tofu` | `terraform` |
| `SECRETS` | `local` (token from `local.mk`) or `vault` | `local` |
| `COUNT` | Servers, 1 to 3, `TOOL=ansible` only. Give the same `COUNT` to `plan` and `up`; `down` does not need it | `1` |
| `ARGOCD_REPO` | `local` serves a snapshot of this folder to Argo CD instead of GitHub | unset (GitHub) |
| `YES` | `1` skips the question in `image-clean` | unset |

## Clean up

Instances cost money while they run. Each needs its own `TOOL` to be destroyed correctly:

```bash
make down ENV=staging TOOL=ansible    # use the TOOL you deployed with
make down ENV=prod TOOL=ansible       # no COUNT needed: down removes every server in the state
rm -f terraform/keys/<env>-rotated.pem   # after step 14, for the env you used
make image-clean                      # baked AMIs and snapshots (small monthly cost)
make vault-down                       # local Vault, if started
```

The Free Tier covers 750 t3.micro hours a month in total, so two environments running all month use it twice over.
t3.small (Helm, Argo CD) is not covered.

## Files

| Path | What |
|---|---|
| `learn/` | The walkthroughs |
| `terraform/` | VPC, security group, key pair, instance, Cloudflare record; writes `keys/<env>.pem`, `ansible/inventory/<env>.ini`, `hosts/<env>.env` |
| `app/index.html` | The page, with a small snake game; reads `config.json` |
| `ansible/`, `puppet/`, `chef/`, `packer/`, `helm/`, `argocd/` | One folder per tool, each with a README |
| `policy/`, `vault/`, `opentofu/`, `docs/` | Rego rules, dev Vault, `tofu.sh`, CI and OpenTofu notes plus `diagram.svg` |
| `lib/`, `hosts/` | Shared shell code; generated `<env>.env` files (git-ignored) |
