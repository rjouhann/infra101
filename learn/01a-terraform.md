# 01a. Terraform: create the infrastructure (Day 0)

> **You will learn:** how Terraform plans, creates and destroys infrastructure, and where it keeps its state.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, plus a DNS record in Cloudflare

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), including `make init`.
- This step is **Day 0: provision**. You create the server but do not configure it. Configuration is Day 1 ([03 Ansible](03-ansible.md)). So you stop after `make up`, and the web server does not answer yet.

## Steps
1. **Look at the layout.** One shared module, and one folder per environment that calls it.
   ```bash
   ls terraform/modules/web terraform/envs
   diff terraform/envs/staging/main.tf terraform/envs/prod/main.tf
   ```
   **You should see:** the module's files (`main.tf`, `dns.tf`, `variables.tf`...) and the folders `staging` and `prod`. The `diff` shows what differs between the environments: the name and the `accent` colour. Everything else lives in the module.
2. **Initialize.** Terraform downloads its providers and connects to the S3 state bucket. Each project or team usually has its own state bucket, versioned and private.
   ```bash
   make init
   ```
   **You should see:** `Terraform has been successfully initialized!`, once for `staging` and once for `prod`: each environment is its own folder with its own state.
3. **Plan.** A plan previews the work and changes nothing.
   ```bash
   make plan ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
   export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
   cd terraform/envs/staging
   terraform plan
   ```
   </details>

   **You should see:** `Plan: 9 to add, 0 to change, 0 to destroy.` (instance, security group, key pair, DNS record, plus the key, inventory and host files Terraform writes).
4. **Apply.** `make up` runs `terraform apply`. Type `yes` when asked.
   ```bash
   make up ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
   export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
   cd terraform/envs/staging
   terraform apply
   mkdir -p ../state   # the read-only copy `make up` saves (state/ exists only after the first make up)
   terraform state pull > ../state/terraform-staging.tfstate
   ```
   </details>

   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`
5. **Read the outputs.** Outputs are values Terraform prints after an apply.
   ```bash
   make url ENV=staging
   cd terraform/envs/staging && terraform output public_ip; cd ../../..
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd terraform/envs/staging
   terraform output -raw url   # the DNS name, or the public IP without Cloudflare
   ```
   </details>

   **You should see:** `http://staging.demo.rjouhann.net` and the instance's public IP. Port 80 does not answer yet: nothing serves the page until Day 1.
6. **List what Terraform tracks.** This is the state.
   ```bash
   cd terraform/envs/staging && terraform state list; cd ../../..
   ```
   **You should see:** `module.web.aws_instance.web[0]`, `module.web.aws_security_group.web`, `module.web.aws_key_pair.this`, `module.web.cloudflare_dns_record.web[0]` and the generated key and files. The state file itself is in your S3 bucket under `staging/terraform.tfstate`. `make up` also saved a read-only copy to look at: open `state/terraform-staging.tfstate` (JSON). `make state ENV=staging` refreshes it. Don't confuse it with `terraform/envs/staging/.terraform/terraform.tfstate`: despite the name, that file only records where the state is (the S3 bucket, key and Region `make init` passed), not your resources. With a remote backend, Terraform keeps the real state only in S3; `terraform state pull` prints it.
7. **Plan again.** Reality now matches the code.
   ```bash
   make plan ENV=staging
   ```
   **You should see:** `No changes. Your infrastructure matches the configuration.`

## Break it on purpose
1. Change the `accent` of `staging` in `terraform/envs/staging/main.tf`, then plan.
   ```bash
   make plan ENV=staging
   ```
   **You should see:** `Plan: 2 to add, 0 to change, 2 to destroy.` The two are `module.web.local_file.host_env` and
   `module.web.local_file.inventory`, marked `-/+ must be replaced`: files on your laptop, rewritten because their content
   changed (the `local_file` resource cannot be edited in place). `aws_instance.web` is not in the list, so the
   server stays. Read `# forces replacement` and `-/+` carefully in a plan: on a server it would mean a new one.
   Put the old value back.
2. Look at the other environment: `prod` is another folder with its own state, so its plan is separate and your accent change does not touch it.
   ```bash
   make plan ENV=prod
   ```
   **You should see:** `Plan: 9 to add`, because nothing exists in `prod`. Do not apply it.

## What just happened
- **Plan, apply, destroy** is the Terraform loop. You review the plan before anything changes.
- Terraform stores what it built in **state**, here in S3 with locking. Without state it cannot know what to change.
- A **module** (`terraform/modules/web`) is code you write once and call with arguments. Each environment is a folder (`terraform/envs/staging`, `terraform/envs/prod`) with a short `main.tf` that calls the module, its own backend and its own state. `ENV` picks the folder. Separate folders mean separate state, separate permissions and separate reviews: a change to staging cannot touch prod.
- **Outputs** pass facts such as the IP to people and to other tools. Terraform also wrote `ansible/inventory/staging.ini` for Day 1.
- `TOOL=ansible` (the default) only sets the server size here. Terraform creates the same server for every tool.

## In real life
- Teams run `plan` on every pull request and `apply` after approval (see [08](08-drift-ci-secrets.md)).
- State lives in a remote, locked, versioned bucket. Losing it is a serious incident.
- Modules, one state per environment or team, and a private registry keep large estates manageable.
- Terraform **workspaces** are another way to keep several states under one folder. They suit short-lived copies of the same stack (a test environment per branch), not long-lived staging and prod.
- **The Ansible inventory.** Here Terraform writes `ansible/inventory/<env>.ini` (`local.inventory` and `local_file.inventory` in `terraform/modules/web/main.tf`) and prints it as the `inventory` output. Teams more often use a **dynamic inventory**: Ansible's [`amazon.aws.aws_ec2`](https://docs.ansible.com/ansible/latest/collections/amazon/aws/aws_ec2_inventory.html) plugin asks AWS for the servers by tag (`project`, `environment`) at each run, so Ansible does not depend on Terraform's files and also sees servers made by other tools. The static file keeps the Day 0 to Day 1 hand-off easy to read.
- Words to know: **provider**, **state**, **module**, **plan**, **apply**.

## Clean up
```bash
make down ENV=staging
```
<details><summary>What make runs</summary>

```bash
export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
cd terraform/envs/staging
terraform destroy   # any TF_VAR_config_tool works: destroy removes everything in the state
```
</details>

Type `yes` when asked. **You should see:** `Destroy complete! Resources: 9 destroyed.` Run this before [01b](01b-opentofu.md): OpenTofu keeps its own state, so it would not see these resources. Its apply would fail on the key pair and security group names (`tf-ansible-staging` already exists), and it would overwrite `terraform/keys/staging.pem`, locking you out of the Terraform server.

The state file stays in S3, now empty (`terraform state list` prints nothing), and the bucket keeps its earlier
versions. Your local copy in `state/` is not touched: it still lists the old server and its private key. Refresh it
with `make state ENV=staging` or delete it.

## Check yourself
1. What does `make plan` change?
2. Where is the state, and why does it matter?
3. Why does the page not load after `make up`?

<details><summary>Answers</summary>

1. Nothing. It only previews the changes.
2. In your S3 bucket. Terraform uses it to know what already exists and what to change.
3. `make up` is Day 0: it creates the server. Installing nginx and the page is Day 1.
</details>

Next: [01b OpenTofu](01b-opentofu.md).
