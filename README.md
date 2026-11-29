# Terraform + Ansible lab

One Free Tier EC2 instance (t3.micro, Amazon Linux 2023, eu-north-1) per environment, created by
Terraform, then configured by Ansible (or another tool, see **Pick the tool**) with nginx and a "Hello, World!" page.

![How the lab works: make runs Terraform, which keeps its state in S3, creates the EC2 instance and the Cloudflare record, then Ansible configures the instance over SSH](docs/diagram.svg)

- **Environments** are Terraform workspaces: `staging` and `prod`. Each has its own state
  in S3 (see **State** below), SSH key, security group, instance and Ansible inventory.
  Per-environment settings are in `locals.environments` in `terraform/variables.tf`. The `default`
  workspace is refused.
- **Access**: HTTP (80) is open to everyone. SSH (22) is open only to your current public IP (`/32`,
  detected from `checkip.amazonaws.com` at each plan), for Ansible. Nothing else is allowed in. Override
  the SSH source with `-var 'allowed_cidrs=["1.2.3.4/32"]'`. If your IP changes, run `make up` again: only
  the security group changes.
- **DNS**: Terraform creates `<env>.demo.rjouhann.net` in Cloudflare (A record, DNS only, TTL 60) pointing
  at the instance. Not proxied, on purpose: Cloudflare's proxy would connect from its own IPs, which the
  security group refuses.
- **Settings** live in `local.mk` (git-ignored, copy `local.mk.example`): the AWS profile, the state bucket
  and the Cloudflare API token. The Makefile exports `AWS_PROFILE` and `CLOUDFLARE_API_TOKEN`; Ansible
  inherits them.
  - AWS: the profile needs EC2 in eu-north-1 (instances, security groups, key pairs, the default VPC) and
    read/write on the state bucket. The resources are tagged `project=terraform-ansible-demo`.
  - Cloudflare: the token needs Zone:Read and DNS:Edit on the zone.
- **State** is remote, in an S3 bucket you create once (eu-north-1, versioned, private), key
  `terraform-ansible-demo/env/<env>/terraform-ansible-demo/terraform.tfstate`, with S3 lockfile locking
  (Terraform 1.10 or newer). `make init` passes the bucket name from `local.mk`.
- **Running it elsewhere**: a CI runner can stay in the default workspace and set `environment`,
  `deployment`, `ssh_public_key` and `write_local_files=false` instead (see `terraform/variables.tf`);
  locally those stay empty and the workspace decides.

## Prerequisites (once)

```bash
brew install hashicorp/tap/terraform ansible
```

```bash
cp local.mk.example local.mk   # then fill it in
make init
```

## Run

```bash
make deploy ENV=staging # terraform apply, then ansible-playbook
make deploy ENV=prod
make url ENV=prod       # http://prod.demo.rjouhann.net
make ssh ENV=staging    # shell on the instance, using hosts/staging.env
```

### Pick the tool

`TOOL` chooses what configures the instance: `ansible` (default), `puppet`, `chef`, `helm`, `argocd` or
`packer`. The page is the same static file in `app/index.html`; each tool only writes `config.json` next to it
(env, fqdn, instance id and type, region, accent, tool), and the footer shows it.

```bash
make deploy ENV=staging TOOL=puppet
```

One tool per instance: the tool name goes into `user_data`, so changing `TOOL` on an existing environment
replaces the instance. The size follows the tool:

| Tool | Instance | Root volume | Extra port |
|---|---|---|---|
| ansible, puppet, chef, packer | t3.micro | 8 GB | none |
| helm | t3.small | 20 GB | 6443 (Kubernetes API, your IP only) |
| argocd | t3.medium | 20 GB | 6443 (Kubernetes API, your IP only) |

Terraform also writes `hosts/<env>.env` (git-ignored) with shell variables for the tools other than Ansible
(`HOST_IP`, `SSH_USER`, `SSH_KEY`, `LAB_ENV`, `LAB_FQDN`, `LAB_ACCENT`, `LAB_INSTANCE_ID`,
`LAB_INSTANCE_TYPE`, `LAB_REGION`, `LAB_TOOL`, `LAB_DEPLOYED_AT`). `make configure` runs `ansible-playbook` for
Ansible and `<tool>/run.sh <env>` for the others; the Puppet, Chef, Helm and Argo CD scripts are placeholders
until those tools are added.

### The same, without make

Credentials for the shell:

```bash
export AWS_PROFILE=my-aws-profile
export CLOUDFLARE_API_TOKEN=...
```

Terraform, in `terraform/` (`init` and the workspaces only once):

```bash
cd terraform
terraform init -backend-config="bucket=my-terraform-state-bucket"
terraform workspace new staging     # first time; afterwards: terraform workspace select staging
terraform plan -out=staging.tfplan
terraform apply staging.tfplan
terraform output url
```

Ansible, in `ansible/` (Terraform wrote `inventory/staging.ini`, with the instance, its SSH key and the page variables):

```bash
cd ../ansible
ansible-playbook -i inventory/staging.ini site.yml
```

Prod is the same with `prod` instead of `staging`. To remove an environment:

```bash
cd ../terraform
terraform workspace select staging
terraform destroy
```

## Clean up

```bash
make down ENV=staging
make down ENV=prod
```

The Free Tier covers 750 t3.micro hours a month in total, so two environments running all month use
it twice over: destroy them when you are done.

## Files

| Path | What |
|---|---|
| `local.mk.example` | Settings to copy into `local.mk`: AWS profile, state bucket, Cloudflare token |
| `docs/diagram.svg` | The diagram above |
| `terraform/` | Default VPC, security group, key pair, instance, Cloudflare record (`dns.tf`); writes `keys/<env>.pem`, `../ansible/inventory/<env>.ini` and `../hosts/<env>.env` |
| `app/index.html` | The page, with a small snake game; reads `config.json` |
| `ansible/site.yml`, `ansible/roles/webserver/` | nginx, the page and `config.json` (`templates/config.json.j2`) |
| `puppet/`, `chef/`, `helm/`, `argocd/` | One `run.sh` each, placeholders for now |

The generated private key is also stored in the Terraform state in S3 (private bucket, encrypted at rest): fine for a lab, not for real use.
