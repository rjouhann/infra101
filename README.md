# Terraform + Ansible demo lab

One Free Tier EC2 instance (t3.micro, Amazon Linux 2023, eu-north-1) per environment, created by
Terraform, then configured by Ansible with nginx and a Kestra-branded "Hello, World!" page.

```mermaid
flowchart LR
  you["make deploy ENV=staging"] --> tf["Terraform"]
  tf -- "state, one key per workspace" --> s3[("S3 bucket<br/>kestra-demo-lab-tfstate")]
  tf -- "creates" --> ec2["EC2 t3.micro<br/>+ security group, key pair"]
  tf -- "A record" --> cf["Cloudflare DNS<br/>staging.demo.rjouhann.net"]
  tf -- "writes inventory + SSH key" --> ans["Ansible"]
  ans -- "SSH from your IP only" --> ec2
  ec2 -- "nginx: Hello, World! page" --> web["Browser"]
  cf -.-> web
```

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
- **Credentials** come from Bitwarden, nothing to renew and nothing on disk:
  - AWS: the permanent key of the IAM user `kestra-demo` (item "AWS kestra-demo"), through the AWS profile
    `kestra-demo` (`credential_process`). Its permissions for this lab are
    `~/Documents/kestra-local-instances/aws/policies/kestra-demo-tf-lab.json`: t3.micro only, and only EC2
    resources tagged `project=terraform-ansible-demo` in eu-north-1. Edit it, then run `apply-iam.sh` there.
  - Cloudflare: the field "API Token" of the item "Cloudflare" (needs Zone:Read and DNS:Edit on rjouhann.net).
  The Makefile sets `AWS_PROFILE` and `CLOUDFLARE_API_TOKEN`; Ansible inherits them.

- **State** is remote, in the S3 bucket `kestra-demo-lab-tfstate-<account id>` (eu-north-1, versioned,
  private, the same bucket as the Kestra demo lab), key
  `terraform-ansible-demo/env/<env>/terraform-ansible-demo/terraform.tfstate`, with S3 lockfile locking
  (Terraform 1.10 or newer). `make init` passes the bucket name. The `kestra-demo` key may use only
  `kestra-demo-lab-tfstate-*` buckets (`~/Documents/kestra-local-instances/aws/policies/kestra-demo-tfstate-s3.json`).
- **Same code in Kestra**: `~/Documents/kestra-demo/deploy.sh` uploads `terraform/` and `ansible/` to a
  Kestra tenant, where the flow `web_server_request` runs them. Kestra stays in the default workspace and
  sets `environment`, `deployment`, `ssh_public_key` and `write_local_files=false` instead (see
  `terraform/variables.tf`); locally those stay empty and the workspace decides.

## Prerequisites (once)

```bash
brew install hashicorp/tap/terraform ansible
```

```bash
bw
```

```bash
make init
```

## Run

```bash
make deploy ENV=staging # terraform apply, then ansible-playbook
make deploy ENV=prod
make url ENV=prod       # http://prod.demo.rjouhann.net
```

### The same, without make

Credentials for the shell (Bitwarden unlocked with `bw`): the AWS profile reads the key from the vault,
and the Cloudflare token comes from the item "Cloudflare".

```bash
export AWS_PROFILE=kestra-demo
export CLOUDFLARE_API_TOKEN="$(bw list items --search Cloudflare | jq -r '.[] | select(.name=="Cloudflare") | .fields[] | select(.name=="API Token") | .value')"
```

Terraform, in `terraform/` (`init` and the workspaces only once):

```bash
cd terraform
terraform init -backend-config="bucket=kestra-demo-lab-tfstate-$(aws sts get-caller-identity --query Account --output text)"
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
it twice over: destroy them after a demo.

## Files

| Path | What |
|---|---|
| `terraform/` | Default VPC, security group, key pair, instance, Cloudflare record (`dns.tf`); writes `keys/<env>.pem` and `../ansible/inventory/<env>.ini` |
| `ansible/site.yml`, `ansible/roles/webserver/` | nginx, the page (`index.html.j2`) and the official Kestra logo (full, on dark) |

The generated private key is also stored in the Terraform state in S3 (private bucket, encrypted at rest): fine for a lab, not for real use.
