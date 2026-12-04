# Infrastructure learning lab

> **Start here: [learn/00-start-here.md](learn/00-start-here.md)**, a guided path of walkthroughs you run yourself.

A personal lab for learning infrastructure. It deploys one small web page on an AWS EC2 instance (Amazon Linux 2023,
in your AWS Region, eu-north-1 by default) and then operates it. Terraform creates the instance and keeps its state in S3. The tool you pick
configures it.

## Day 0, Day 1, Day 2

- **Day 0, provision:** create the infrastructure (server, network rules, DNS, state). Terraform, OpenTofu, policy.
- **Day 1, configure:** install and set up the app. Ansible, Puppet, Chef, Packer, Kubernetes (Helm, Argo CD).
- **Day 2, operate:** keep it running: patch, scale, detect drift, audit the live infrastructure, run CI.

`make up` is Day 0, `make configure` is Day 1, `make deploy` runs both.

![How the lab works: make runs Terraform, which is checked by a conftest policy, keeps its state in S3, creates the EC2 instance and the Cloudflare record, then a configuration tool (Ansible, Puppet, Chef, Helm, Argo CD or a Packer image) sets up the instance; on Day 2, make drift and make audit check the live infrastructure](docs/diagram.svg)

## Quick start

Fork the repo, then clone your fork. You push your own changes, the optional CI setup needs pull requests, repo variables and secrets on a repo you own, and Argo CD in GitHub mode reads your fork. On github.com/rjouhann/infra101 choose Fork, or run:

```bash
gh repo fork rjouhann/infra101 --clone && cd infra101
```

GitHub turns Actions and scheduled workflows off in a new fork. Enable them in the fork's Actions tab if you set up CI ([docs/ci.md](docs/ci.md)). The workflows skip until the repo variable `AWS_ROLE_ARN` is set.

Install the tools once:

```bash
brew install hashicorp/tap/terraform ansible awscli   # required
brew install packer                                    # optional: TOOL=packer
brew install conftest opa                              # optional: make policy, make audit
brew install kubectl helm                              # optional: Helm and Argo CD clusters
brew install opentofu                                  # optional: BIN=tofu
```

You also need an AWS profile (see [Settings](#settings)); a Cloudflare API token is optional. `make state-bucket` creates the
S3 state bucket. Puppet, Chef, Helm and Argo CD run on the instance, so nothing else is installed locally.

```bash
cp local.mk.example local.mk     # then fill it in
make state-bucket                # once: creates infra101-tfstate-<account id>, put its name in local.mk
make init                        # once: S3 backend for the staging and prod folders
make deploy ENV=staging          # Terraform apply, then Ansible
make url ENV=staging             # prints http://staging.demo.rjouhann.net (the instance IP without Cloudflare)
make down ENV=staging            # destroy it when you are done
```

<details><summary>What make runs</summary>

```bash
# state-bucket, init, deploy, url, down: see learn/00 and learn/01a for each one. In short:
aws s3api create-bucket --bucket infra101-tfstate-<account id> --region $AWS_REGION ...   # make state-bucket
terraform init -backend-config="bucket=$TF_STATE_BUCKET" -backend-config="region=$AWS_REGION"   # make init, in terraform/envs/staging and prod
terraform apply, then ansible-playbook -i inventory/staging.ini site.yml                    # make deploy
terraform output -raw url                                                                   # make url
terraform destroy                                                                           # make down
```
</details>

## Learning path

Costs are for the instance only, while it runs.

| Day | Step | What you learn | Command | Cost |
|---|---|---|---|---|
| 0 | [01a Terraform](learn/01a-terraform.md) | Plan, apply, state, modules | `make up ENV=staging` | t3.micro |
| 0 | [01b OpenTofu](learn/01b-opentofu.md) | Same steps, open-source fork | `make up ENV=staging BIN=tofu` | t3.micro |
| 0 | [02 Policy](learn/02-policy.md) | Rules checked on the plan | `make policy ENV=staging` | free |
| 1 | [03 Ansible](learn/03-ansible.md) | Push over SSH, agentless | `make deploy ENV=staging` | t3.micro |
| 1 | [04 Puppet and Chef](learn/04-puppet-chef.md) | Declared state, agents | `make deploy ENV=staging TOOL=puppet` | t3.micro |
| 1 | [05 Packer](learn/05-packer.md) | Baked images, immutable servers | `make image` | t3.micro, small AMI |
| 1 | [06 Kubernetes](learn/06-kubernetes.md) | Containers, Helm, GitOps | `make deploy ENV=staging TOOL=helm` | t3.small |
| 2 | [07 Operate](learn/07-operate.md) | Patch, scale, rotate a key | `make patch`, `make rotate-key` | 2 x t3.micro |
| 2 | [08 Drift and policy](learn/08-drift-policy.md) | Drift, audit the live infrastructure with the policy rules | `make drift ENV=staging`, `make audit ENV=staging` | t3.micro |

Run `make down` with the same `ENV` and `TOOL` when you finish a step that creates a server. Tool references:
[ansible](ansible/README.md), [puppet](puppet/README.md), [chef](chef/README.md), [packer](packer/README.md),
[helm](helm/README.md), [argocd](argocd/README.md), [policy](policy/README.md),
[CI](docs/ci.md), [OpenTofu](docs/opentofu.md).

Terraform creates the infrastructure. The Day 1 tools decide what runs on it. Push tools (Ansible, Helm) reach out from
your laptop. Pull tools (Puppet and Chef agents, Argo CD) fetch their own state. Packer bakes the image first.

## Policy and audit

`make policy` and `make audit` run the same rules (`policy/terraform.rego`) at two moments. Only the input differs.

| | `make policy` | `make audit` |
|---|---|---|
| Question | Is my code allowed? | Is what runs allowed? |
| Input | A plan: what Terraform would create from the code | The live state, read from AWS by a refresh-only plan that is never applied |
| When | Before you deploy (Day 0, lab 02) | While the infrastructure runs (Day 2, lab 08) |
| Needs a deploy | No | Yes. With nothing deployed, it passes and says so |
| Catches | A bad change in the code, before it is live | A change made outside the code, for example a port opened in the AWS console |

Each one misses what the other catches. With only `make policy`, a console change is never seen, because the code is still clean. With only `make audit`, a bad change in the code is seen only once it is live. They stay two targets because they run at different times: real teams check the plan on every pull request and audit the live account on a schedule.

## Real life vs this lab

| This lab | Real teams |
|---|---|
| One VM per environment | Fleets and autoscaling groups behind a load balancer |
| One tool per instance | Chained tools: Packer bakes, Terraform provisions, Ansible or Helm finish |
| Masterless Puppet and Chef, pushed by you | A server, with agents checking in every 30 minutes |
| k3s, one node | Managed clusters: EKS, GKE, AKS |
| Secrets in `local.mk` and the CI settings | A secrets manager (Vault, AWS Secrets Manager) with short-lived credentials |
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

Each environment is a folder, `terraform/envs/staging` and `terraform/envs/prod`, that calls the shared module
`terraform/modules/web`. Each has its own backend and state in S3, SSH key, security group, instance and Ansible
inventory. What differs per environment (the name and the accent colour) is in `envs/<env>/main.tf`. `ENV` picks the
folder; anything other than `staging` or `prod` is refused.

## Choosing the tool (`TOOL`)

`TOOL` is what configures the instance: `ansible` (default), `puppet`, `chef`, `helm`, `argocd` or `packer`. The
page is the same static file, `app/index.html`. Each tool writes a `config.json` next to it (environment, hostname,
instance id and type, region, accent, tool), and the page footer shows it.

```bash
make deploy ENV=staging TOOL=puppet
```

One tool per instance. The tool name goes into `user_data`, so switching `TOOL` on an existing environment replaces
the instance. Use the same `TOOL` for `plan` and `down` as for `up`. The size follows the tool (`local.tools` in
`terraform/modules/web/variables.tf`):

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
- With a Cloudflare token, Terraform creates `<env>.demo.rjouhann.net`: an A record per instance, DNS only, TTL 60. It is not
  proxied: Cloudflare's proxy would connect from IPs the security group refuses.
- **The name does not resolve right after a deploy?** `make down` deleted the record, and your Mac or router still
  remembers "this name does not exist" (negative caching) for a few minutes. The server is fine: open the IP from
  `hosts/<env>.env`, or check the record with `dig +short <env>.demo.rjouhann.net @1.1.1.1`. On macOS, clear the cache
  with `sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder`; a router cache clears by itself.

## Settings

Settings live in `local.mk` (git-ignored, copy `local.mk.example`): the AWS profile, the AWS Region, the state bucket and the
optional Cloudflare token. The Makefile exports `AWS_PROFILE`, `AWS_REGION` and `CLOUDFLARE_API_TOKEN` to the tools.

- AWS: the profile needs EC2 in your Region (default eu-north-1, set `AWS_REGION` in `local.mk`; instances, security groups, key pairs, default VPC) and read and write
  on the state bucket. Resources are tagged `project=infra101`.
- A new AWS account is a good fit for this lab. AWS's [new sign-up](https://aws.amazon.com/free/) lets you sign in with
  Google, GitHub, Apple or Amazon, and most new customers do not need a credit card (AWS may still ask to verify). The
  [Free plan](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/free-tier-plans.html) gives $100 in credits at
  sign-up plus up to $100 more for trying services, valid for 6 months or until the credits run out. The Region is set
  from your address and cannot be changed, so set `AWS_REGION` in `local.mk` to it (AWS Settings, project overview).
- Cloudflare (optional): the token needs Zone:Read and DNS:Edit on the zone. Leave `CLOUDFLARE_API_TOKEN` empty to skip DNS: Terraform creates no record, and `make url` and the tools use the instance's public IP.

## State

State is remote, in an S3 bucket you create once with `make state-bucket` (in your Region, versioned, private), with S3 lockfile locking
(Terraform 1.10 or newer). `make init` passes the bucket name from `local.mk`. Keys:

- Terraform: `<env>/terraform.tfstate` (`staging/terraform.tfstate`, `prod/terraform.tfstate`)
- OpenTofu (`BIN=tofu`): `tofu/<env>/terraform.tfstate`, so the tools never share state. Use one tool at a time: `make init BIN=tofu` switches to OpenTofu, `make init` back. Destroy what one tool created before switching (`make down`): both would create the same names, so an apply next to the other tool's servers fails.

To look at it, `make up` also saves a read-only copy in `state/<bin>-<env>.tfstate` (git-ignored). `make state ENV=…`
refreshes it at any time. Terraform never reads that copy: editing it changes nothing.

A CI runner works in the same folders (`terraform/envs/<env>`) and sets `ssh_public_key` and
`write_local_files=false` (see `terraform/envs/<env>/variables.tf`). The generated private key is also in the state
(private, encrypted bucket): fine for a lab, not for real use.

## Make targets

Run `make <target>` with variables after it.

| Target | What it does |
|---|---|
| `init` | Configure the S3 backend of the `staging` and `prod` folders |
| `plan` | `terraform plan` for `ENV` |
| `up` | `terraform apply` for `ENV` |
| `configure` | Run the tool's configuration step on the existing instance |
| `deploy` | `up`, then `configure` |
| `url` | Print the page URL |
| `ssh` | Open a shell on the instance, using `hosts/<env>.env` |
| `down` | Destroy `ENV` |
| `policy` | Plan, then check the plan against `policy/*.rego` with conftest |
| `audit` | Refresh-only plan (nothing changes), then check the live state against `policy/*.rego` with conftest |
| `drift` | Plan only: no drift, drift or error |
| `image` | Bake the AMI used by `TOOL=packer` |
| `image-clean` | Deregister every baked AMI and delete its snapshots (asks first) |
| `puppet-agent` | Install a systemd timer that re-runs `puppet apply` every 2 minutes (`TOOL=puppet`) |
| `patch` | Ansible: apply security updates one server at a time, reboot only if needed |
| `rotate-key` | Ansible: replace the SSH key on every server of `ENV`, removing the old one last |

| Variable | Values | Default |
|---|---|---|
| `ENV` | `staging` or `prod` | `staging` |
| `TOOL` | `ansible`, `puppet`, `chef`, `helm`, `argocd`, `packer` | `ansible` |
| `BIN` | `terraform` or `tofu` | `terraform` |
| `COUNT` | Servers, 1 to 3, `TOOL=ansible` only. Give the same `COUNT` to `plan` and `up`; `down` does not need it | `1` |
| `ARGOCD_REPO` | `local` serves a snapshot of this folder to Argo CD instead of GitHub | unset (GitHub) |
| `ARGOCD_REPO_URL` | Git address for Argo CD in GitHub mode | your `origin` remote |
| `YES` | `1` skips the question in `image-clean` | unset |

## Clean up

Instances cost money while they run. Each needs its own `TOOL` to be destroyed correctly:

```bash
make down ENV=staging TOOL=ansible    # use the TOOL you deployed with
make down ENV=prod TOOL=ansible       # no COUNT needed: down removes every server in the state
rm -f terraform/keys/<env>-rotated.pem   # after step 07, for the env you used
make image-clean                      # baked AMIs and snapshots (small monthly cost)
```

`make down` empties the state in S3 but keeps the file and its earlier versions (the bucket is versioned). The local
copies in `state/` are not updated: refresh them with `make state ENV=…` or delete the folder (`rm -rf state`).

The Free Tier covers 750 t3.micro hours a month in total, so two environments running all month use it twice over.
t3.small (Helm, Argo CD) is not covered.

## Files

| Path | What |
|---|---|
| `learn/` | The walkthroughs |
| `terraform/` | `modules/web` (VPC lookup, security group, key pair, instance, Cloudflare record) and `envs/staging`, `envs/prod` (backend, providers, module call); writes `keys/<env>.pem`, `ansible/inventory/<env>.ini`, `hosts/<env>.env` |
| `app/index.html` | The page, with a small snake game; reads `config.json` |
| `ansible/`, `puppet/`, `chef/`, `packer/`, `helm/`, `argocd/` | One folder per tool, each with a README |
| `policy/`, `docs/` | Rego rules (plan and live state), CI and OpenTofu notes plus `diagram.svg` |
| `lib/`, `hosts/` | Shared shell code; generated `<env>.env` files (git-ignored) |
