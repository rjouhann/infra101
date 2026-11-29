# Terraform + Ansible lab

One Free Tier EC2 instance (t3.micro, Amazon Linux 2023, eu-north-1) per environment, created by
Terraform, then configured by Ansible with nginx and a "Hello, World!" page.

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
```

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
| `terraform/` | Default VPC, security group, key pair, instance, Cloudflare record (`dns.tf`); writes `keys/<env>.pem` and `../ansible/inventory/<env>.ini` |
| `ansible/site.yml`, `ansible/roles/webserver/` | nginx and the page (`index.html.j2`, with a small snake game) |

The generated private key is also stored in the Terraform state in S3 (private bucket, encrypted at rest): fine for a lab, not for real use.
