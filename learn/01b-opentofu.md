# 01b. OpenTofu: the same steps, the open-source fork (Day 0)

> **You will learn:** that OpenTofu runs the same code with the same commands, and how it differs from Terraform.
> **Time:** about 10 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** the same as 01a: 1 EC2 instance, a security group, a key pair, plus a DNS record

## Before you start
- Step [01a Terraform](01a-terraform.md) done and cleaned up: `make down ENV=staging` with Terraform, then `cd terraform/envs/staging && terraform state list` prints nothing. Use the tools one after the other, never with live resources from both: both create the same names, so an OpenTofu apply next to Terraform's servers fails on the duplicate key pair and security group (and would overwrite the key file).
- Then `make init BIN=tofu` (step 2) switches the folder to OpenTofu.
- `brew install opentofu`, and the one-time setup in [00 Start here](00-start-here.md).
- Like 01a, this is Day 0: stop after `make up`. Nothing configures the server.

## Steps
`BIN=tofu` on every command picks OpenTofu. Use one tool at a time: `make init BIN=tofu` switches the `terraform/` folder to OpenTofu, and a plain `make init` switches back to Terraform. If you forget, `make plan` stops with an init error. OpenTofu has its own state path.
1. **Check the tool.**
   ```bash
   tofu version
   ```
   **You should see:** `OpenTofu v1.` and a version number.
2. **Initialize.**
   ```bash
   make init BIN=tofu
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   for e in staging prod; do
     (cd terraform/envs/$e && tofu init -upgrade -reconfigure -backend-config="bucket=$TF_STATE_BUCKET" \
       -backend-config="region=$AWS_REGION" -backend-config="key=tofu/$e/terraform.tfstate")
   done   # -reconfigure switches the folders from Terraform to OpenTofu; the key keeps OpenTofu's state apart
   ```
   </details>

   **You should see:** `OpenTofu has been successfully initialized!` `git status` now shows `terraform/envs/*/.terraform.lock.hcl` modified: OpenTofu wrote its own registry entries. That is expected.
3. **Plan.**
   ```bash
   make plan ENV=staging BIN=tofu
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
   export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
   cd terraform/envs/staging && tofu plan   # same as terraform plan; `apply`, `output -raw url` and `destroy` work the same way
   ```
   </details>

   **You should see:** `Plan: 9 to add, 0 to change, 0 to destroy.` The same plan as Terraform.
4. **Apply.** Type `yes` when asked.
   ```bash
   make up ENV=staging BIN=tofu
   ```
   <details><summary>What make runs</summary>

   ```bash
   # same exports as step 3
   cd terraform/envs/staging
   tofu apply
   mkdir -p ../../../state   # the read-only copy `make up` saves
   tofu state pull > ../../../state/tofu-staging.tfstate
   ```
   </details>

   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`
5. **Read the outputs.**
   ```bash
   make url ENV=staging BIN=tofu
   ```
   <details><summary>What make runs</summary>

   ```bash
   cd terraform/envs/staging && tofu output -raw url
   ```
   </details>

   **You should see:** `http://staging.demo.rjouhann.net`. Port 80 does not answer yet: configuration is Day 1.
6. **Compare the state locations.** Use your bucket name from `local.mk`.
   ```bash
   aws s3 ls s3://<your state bucket>/
   ```
   **You should see:** two kinds of keys: `staging/` and `prod/` (Terraform) and `tofu/` (OpenTofu).
7. **See what OpenTofu changed in the lock file.**
   ```bash
   git diff --stat terraform/envs
   ```
   **You should see:** the lock file modified: its providers now come from `registry.opentofu.org`. `make init` (Terraform) writes them back, or run `git checkout terraform/envs`.

## Break it on purpose
Run these while OpenTofu's staging is up (after step 4), before you clean up.

1. **Use a flag only OpenTofu has.** Change the `accent` of `staging` in `terraform/envs/staging/main.tf` (as in 01a), then
   plan without the two local files it touches:
   ```bash
   cd terraform/envs/staging && tofu plan -exclude=module.web.local_file.host_env -exclude=module.web.local_file.inventory; cd ../../..
   ```
   **You should see:** no resource in the plan, only `Changes to Outputs` (the `inventory` output shows the new accent:
   outputs are not resources, so `-exclude` does not skip them) and `Warning: Resource targeting is in effect`. Without
   the two flags, the plan replaces both files. The resources live in the module, hence the `module.web.` prefix in
   their address (`tofu state list` shows it). `-exclude` skips resources; Terraform has only `-target`, the
   opposite. Try the same with `terraform plan -exclude=...`: `Failed to parse command-line flags`. This is how the two tools drift
   apart: same language, a few features on one side only. Put the old accent back.
2. **Forget to switch.** Run Terraform in the folder OpenTofu initialized:
   ```bash
   make plan ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   # no BIN, so make runs Terraform in the folder OpenTofu initialized
   cd terraform/envs/staging && terraform plan
   ```
   </details>

   **You should see:** an error that asks for `terraform init`, such as `Error: Inconsistent dependency lock file`
   with `provider registry.terraform.io/hashicorp/aws: required by this configuration but no version is selected`. The lock file and the providers now come from
   OpenTofu's registry; Terraform refuses to guess. Nothing was touched. Keep going with `BIN=tofu`; the switch back
   (`make init`) comes after the clean up.

## Terraform vs OpenTofu: the main differences

| | Terraform | OpenTofu |
|---|---|---|
| Licence | [Business Source License 1.1](https://www.hashicorp.com/en/bsl) since August 2023 ([FAQ](https://www.hashicorp.com/license-faq)) | [MPL 2.0](https://github.com/opentofu/opentofu/blob/main/LICENSE), open source |
| Owner | HashiCorp, now part of IBM ([deal closed 27 February 2025](https://newsroom.ibm.com/2025-02-27-ibm-completes-acquisition-of-hashicorp,-creates-comprehensive,-end-to-end-hybrid-cloud-platform)) | A [Linux Foundation project](https://www.linuxfoundation.org/press/announcing-opentofu) since September 2023, with a public [RFC process](https://github.com/opentofu/opentofu/tree/main/rfc) |
| Registry | [registry.terraform.io](https://registry.terraform.io/) | [The OpenTofu Registry](https://search.opentofu.org/) |
| Commercial platform | [HCP Terraform](https://developer.hashicorp.com/terraform/cloud-docs) | None of its own: use a third-party platform |

Features OpenTofu added that Terraform (up to 1.17) does not have:

| Feature | OpenTofu since |
|---|---|
| [Client-side state encryption](https://opentofu.org/docs/language/state/encryption/) | [1.7](https://opentofu.org/docs/v1.7/intro/whats-new/) |
| [Variables and locals in the backend block](https://opentofu.org/docs/language/settings/backends/configuration/#variables-and-locals) (early evaluation) | [1.8](https://opentofu.org/docs/v1.8/intro/whats-new/) |
| [Provider `for_each`](https://opentofu.org/docs/language/providers/configuration/#for_each-multiple-instances-of-a-provider-configuration) | [1.9](https://opentofu.org/docs/v1.9/intro/whats-new/) |
| [`-exclude` flag](https://opentofu.org/docs/cli/commands/plan/#planning-options) (Terraform has only [`-target`](https://developer.hashicorp.com/terraform/cli/commands/plan#resource-targeting)) | [1.9](https://opentofu.org/docs/v1.9/intro/whats-new/) |

Gaps close in both directions. OpenTofu 1.8 allowed variables in [module sources](https://opentofu.org/docs/language/modules/sources/#support-for-variable-and-local-evaluation); Terraform added the same in 1.15. Terraform shipped [ephemeral resources](https://developer.hashicorp.com/terraform/language/block/ephemeral) first (1.10); OpenTofu [followed](https://opentofu.org/docs/language/ephemerality/) in 1.11. Check both release notes ([OpenTofu](https://opentofu.org/docs/v1.12/intro/whats-new/), [Terraform](https://github.com/hashicorp/terraform/blob/main/CHANGELOG.md)) before you rely on a gap.

- **Same code:** both read `.tf` files with the same providers. Each project adds features, so newer syntax can work in only one.
- **State:** the [migration guide](https://opentofu.org/docs/intro/migration/) says to back up the state, run `tofu init`, then check that `plan` shows no changes. Older guides were per Terraform version, up to Terraform 1.9.x; the newer your Terraform, the more you should test first.
- **For a buyer:** the choice is licence, vendor risk and features. The BSL limits some commercial use, such as competing products. OpenTofu stays open source under neutral governance. Terraform comes with HashiCorp's commercial products and support.

Links checked on 30 November 2026 (Terraform 1.17, OpenTofu 1.13).

## What just happened
- You ran the same code with a different program and got the same plan and the same infrastructure.
- `BIN=tofu` keeps a separate state key (`tofu/<env>/`), so trying it is safe.
- Switching tools is an explicit `make init`. The two tools record providers under different registry names, so the lock file changes each time.

## In real life
- Teams choose by licence, support and tooling. The code is nearly the same, so switching is a project, not a rewrite.
- Many pipelines let a variable pick the binary, as `BIN` does here.
- A team picks one tool. Switching is an explicit init and a state migration, which is what the lab mimics.
- **The Ansible inventory.** Here Terraform writes `ansible/inventory/<env>.ini` (`local.inventory` and `local_file.inventory` in `terraform/modules/web/main.tf`) and prints it as the `inventory` output. Teams more often use a **dynamic inventory**: Ansible's [`amazon.aws.aws_ec2`](https://docs.ansible.com/ansible/latest/collections/amazon/aws/aws_ec2_inventory.html) plugin asks AWS for the servers by tag (`project`, `environment`) at each run, so Ansible does not depend on Terraform's files and also sees servers made by other tools. The static file keeps the Day 0 to Day 1 hand-off easy to read.
- Words to know: **fork**, **BSL**, **MPL**, **state encryption**, **provider registry**.

## Clean up
```bash
make down ENV=staging BIN=tofu
make init            # switch back to Terraform for the next steps
```
<details><summary>What make runs</summary>

```bash
export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
cd terraform/envs/staging && tofu destroy && cd ../../..
for e in staging prod; do   # make init: back to Terraform, with its own state keys
  (cd terraform/envs/$e && terraform init -upgrade -reconfigure -backend-config="bucket=$TF_STATE_BUCKET" \
    -backend-config="region=$AWS_REGION")
done
```
</details>

Type `yes` when asked. **You should see:** `Destroy complete! Resources: 9 destroyed.`

The state file stays in S3 (under `tofu/staging/`), now empty (`tofu state list` prints nothing), and the bucket keeps its earlier
versions. Your local copy in `state/` is not touched: it still lists the old server and its private key. Refresh it
with `make state ENV=staging BIN=tofu` or delete it.

## Check yourself
1. Why did OpenTofu appear?
2. Why does the lab keep separate state for the two tools?
3. Name one feature OpenTofu has that Terraform does not.

<details><summary>Answers</summary>

1. HashiCorp changed Terraform's licence in 2023 and the community forked the last open version.
2. So the tools never share or overwrite each other's state, and nothing is created twice.
3. Client-side state encryption, provider `for_each` or the `-exclude` flag.
</details>

Next: [02 Policy](02-policy.md).
