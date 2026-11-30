# 08. Drift, CI and secrets (Day 2)

> **You will learn:** how to detect infrastructure that no longer matches the code, review plans in a pull request with no stored AWS key, and keep secrets in Vault.
> **Time:** about 30 minutes · **Cost:** about 1 cent per hour (t3.micro) for part A, free otherwise · **Creates in AWS:** part A: 1 EC2 instance, a security group, a key pair, plus a DNS record. Parts B and C: nothing

## Before you start
- The one-time setup in [00 Start here](00-start-here.md), and an AWS console login for the same account.
- Part B steps 4 to 6 need the repository pushed to GitHub. Parts B 1 to 3 run locally.
- Part C needs `brew install orbstack` and OrbStack running. OrbStack replaces Docker Desktop and provides the `docker` command.
- References: [docs/ci.md](../docs/ci.md), [vault/README.md](../vault/README.md).

## Part A. Drift

1. **Deploy staging.** A drift check compares reality with the code, so something must exist.
   ```bash
   make deploy ENV=staging
   ```
   **You should see:** `Apply complete! Resources: 9 added, 0 changed, 0 destroyed.`
2. **Check for drift.**
   ```bash
   make drift ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   export TF_VAR_region=$AWS_REGION TF_VAR_config_tool=ansible TF_VAR_instance_count=1
   export TF_VAR_dns_enabled=true   # false if you have no Cloudflare token; with true, export CLOUDFLARE_API_TOKEN too
   cd terraform/envs/staging
   terraform plan -detailed-exitcode -input=false -lock-timeout=5m > /dev/null; echo $?   # 0 no drift, 2 drift, 1 error
   ```
   </details>

   **You should see:** `No drift (staging)`.
3. **Change something by hand.** In the AWS console, your Region (eu-north-1 by default), open EC2 > Instances, select `tf-ansible-staging`, then Actions > Instance settings > Manage tags. Add a tag `owner` with value `me`.
4. **Check again.**
   ```bash
   make drift ENV=staging
   ```
   **You should see:** `Drift found (staging): run make plan ENV=staging to see it`.
5. **See what differs, then fix it.** Applying the code removes what the code does not have.
   ```bash
   make plan ENV=staging
   make up ENV=staging
   ```
   **You should see:** `~ update in-place` on `module.web.aws_instance.web[0]` with `1 to change`, then `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.` Run `make drift ENV=staging` again: `No drift (staging)`.

**Break it on purpose.** In the console, add an inbound SSH rule from `0.0.0.0/0` to the security group `tf-ansible-staging`. Run `make drift ENV=staging` (drift found), then `make policy ENV=staging`. The policy passes, because it checks the plan and the plan removes the rule. Policy checks what you are about to do. Drift checks what already happened. Fix it with `make up ENV=staging`.

Terraform does not see inside the machine. If you delete the page on the server, `make drift` still says `No drift`. `make configure ENV=staging` repairs it.

## Part B. CI: a plan on every pull request

1. **Read the workflow.** It is the recipe CI follows.
   ```bash
   sed -n 1,40p .github/workflows/terraform.yml
   ```
   **You should see:** the comments, then `name: terraform` and `on: pull_request`.
2. **Check the workflow files** (needs `brew install actionlint`).
   ```bash
   actionlint
   ```
   **You should see:** no output.
3. **Run the checks CI runs.**
   ```bash
   (cd terraform && terraform fmt -check -recursive) && (cd terraform/envs/staging && terraform validate)
   make policy ENV=staging
   ```
   **You should see:** `Success! The configuration is valid.` and the conftest pass line.
4. **One-time GitHub setup** (details in [docs/ci.md](../docs/ci.md#one-time-setup)). Create the AWS OIDC role with an admin session, then:
   ```bash
   gh variable set AWS_ROLE_ARN --body '<the role ARN>'
   gh variable set TF_STATE_BUCKET --body '<your state bucket>'
   gh secret set CLOUDFLARE_API_TOKEN   # optional: skip it if you do not use Cloudflare
   ```
   Then create the GitHub environment `production` with yourself as required reviewer (Settings > Environments).
5. **Open a pull request.** Change the `accent` of `staging` in `terraform/envs/staging/main.tf`, then:
   ```bash
   git switch -c try-ci
   git add terraform/envs/staging/main.tf
   git commit -m "Try the CI plan"
   git push -u origin try-ci
   gh pr create --fill
   ```
   **You should see:** after 1 to 3 minutes, two bot comments, `Terraform plan: staging` and `Terraform plan: prod`, each with the plan summary and `Policy: passed`.
6. **Run it by hand.** Actions tab > terraform > Run workflow, then choose `env`, `action: plan` and `tool`. Apply and destroy exist only here, never on merge. Prod waits for a reviewer.

**Break it on purpose.** In the pull request, set the instance type to `t3.large` and push. The comment says `Policy: FAILED` and the merge is blocked. Revert the commit and the check goes green.

## Part C. Secrets with Vault

1. **Start Vault.** It runs as a container in OrbStack, in dev mode, and the script writes the lab's secrets into it.
   ```bash
   make vault-up
   ```
   <details><summary>What make runs</summary>

   ```bash
   docker compose -f vault/compose.yml up -d
   until docker exec -e VAULT_ADDR=http://127.0.0.1:8200 lab-vault vault status; do sleep 1; done
   ./vault/seed.sh   # vault kv put secret/lab/cloudflare api_token=... (if you have a token) and secret/lab/page message=...
   ```
   </details>

   **You should see:** a container `lab-vault` starting, then `Seeded secret/lab/cloudflare` and `Seeded secret/lab/page` (the first only if you have a token).
2. **Read a secret back.** The page message is not sensitive.
   ```bash
   docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token lab-vault \
     vault kv get -field=message secret/lab/page
   ```
   **You should see:** `Hello from Vault`. The web UI is at http://127.0.0.1:8200 (token `dev-only-token`).
3. **Plan with the token from Vault.** The Makefile reads the Cloudflare token from Vault instead of `local.mk`.
   ```bash
   make plan ENV=prod SECRETS=vault
   ```
   <details><summary>What make runs</summary>

   ```bash
   export VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN=dev-only-token TF_VAR_use_vault=true
   export CLOUDFLARE_API_TOKEN=$(docker exec -e VAULT_ADDR=$VAULT_ADDR -e VAULT_TOKEN=$VAULT_TOKEN lab-vault vault kv get -field=api_token secret/lab/cloudflare)
   # then the exports and terraform plan from 01a, in terraform/envs/prod
   ```
   </details>

   **You should see:** a normal plan, with `vault_message = "Hello from Vault"` among the outputs. `make plan ENV=prod` without `SECRETS=vault` gives the same plan without that line.

**Break it on purpose.** Run `make vault-down`, then `make plan ENV=prod SECRETS=vault`. **You should see:** an error, because there is no token to read. Dev mode keeps everything in memory, so stopping Vault forgets every secret. Run `make vault-up` to restore it.

## What just happened
- **Drift** is a gap between code and reality. `make drift` runs a plan and reads its exit code: 0 no changes, 2 drift, 1 error. The code is the source of truth.
- CI ran the same commands on a clean machine for every change, so the reviewer sees the **plan** next to the code diff. Nothing is applied from a pull request.
- **OIDC:** the job trades a short-lived GitHub token for AWS credentials that last an hour. No AWS key is stored in GitHub, so none can leak.
- Vault gave the token **when needed**, and nothing was written to a file. Caveat: a value Terraform reads from Vault is written to its state. Fine for a greeting, not for a password.

## In real life
- A scheduled job plans every environment daily (this repo: `drift.yml`, 06:00 UTC). Drift opens a ticket. Sometimes a console change was an emergency fix and the code must follow it.
- CI plans on every pull request. Apply happens after approval, often with a change ticket. The CI role is narrow. Fork pull requests get no secrets.
- A real Vault is highly available, uses TLS, and never hands out a root token. **Dynamic secrets** are the big win: a credential that lives for minutes, then disappears.
- Words to know: **drift**, **source of truth**, **OIDC**, **approval gate**, **KV engine**, **token**, **policy**, **dynamic secret**.

## Clean up
```bash
make down ENV=staging
make vault-down
gh pr close try-ci --delete-branch    # only if you opened the test pull request
```
**You should see:** `Destroy complete!`, the Vault container stopped and removed, and the pull request closed.

## Check yourself
1. What exit code does a plan with drift return?
2. Why is OIDC safer than a stored key?
3. What happens to the secrets when you stop the dev Vault?

<details><summary>Answers</summary>

1. Exit code 2 (`-detailed-exitcode`). 0 means no changes, 1 means an error.
2. The credentials are short-lived and issued per run, so nothing long-lived can leak.
3. They are gone: dev mode keeps everything in memory.
</details>

Back to the [start page](00-start-here.md).
