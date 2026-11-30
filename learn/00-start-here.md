# Start here

You deploy one small web page on AWS and then operate it. Each step teaches one idea.

## Day 0, Day 1, Day 2

| Day | Word | What it means | Tools here |
|---|---|---|---|
| Day 0 | **Provision** | Create the infrastructure: server, network rules, DNS, state | Terraform, OpenTofu, policy |
| Day 1 | **Configure** | Install and set up the app on it | Ansible, Puppet, Chef, Packer, Kubernetes |
| Day 2 | **Operate** | Keep it running: patch, scale, detect drift, manage secrets, run CI | Ansible, Terraform, CI, Vault |

Why the split matters: each day has a different job, different tools and a different owner. Mixing them makes both
code and mistakes harder to see. Here, `make up` is Day 0 and `make configure` is Day 1. `make deploy` runs both.

## One-time setup

1. **Fork the repo, then clone your fork.** On github.com/rjouhann/infra101 choose Fork, then clone your copy. Or run:
   ```bash
   gh repo fork rjouhann/infra101 --clone && cd infra101
   ```
   Why: you push your own changes, lab 08 needs pull requests, repo variables and secrets on a repo you own, and Argo CD in GitHub mode reads your fork.
   GitHub turns Actions and scheduled workflows off in a new fork. Enable them in the fork's Actions tab when you reach lab 08. The workflows skip until `AWS_ROLE_ARN` is set.
2. **Install the core tools.**
   ```bash
   brew install hashicorp/tap/terraform ansible awscli
   ```
3. **Install the optional tools** when a step needs them.
   ```bash
   brew install opentofu                # step 01b
   brew install conftest opa            # step 02
   brew install packer                  # step 05
   brew install kubectl helm            # step 06
   brew install actionlint              # step 08 (optional)
   brew install orbstack                # step 08 (OrbStack replaces Docker Desktop; then start it)
   ```
4. **Get three things ready.**
   - An AWS profile that can use EC2 in your Region (default eu-north-1, set `AWS_REGION` in `local.mk`). A new AWS account works well: you can sign in with Google, GitHub, Apple or Amazon, most new customers need no credit card, and the Free plan gives $100 in credits at sign-up plus up to $100 more for trying services (6 months or until they run out). See [aws.amazon.com/free](https://aws.amazon.com/free/) and the [Free plan docs](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/free-tier-plans.html). Its Region comes from your address and cannot be changed: it is shown in AWS Settings, project overview.
   - An S3 bucket for Terraform's state: you create it in step 6 (`make state-bucket`).
   - (Optional) A Cloudflare token with Zone:Read and DNS:Edit on the zone. Terraform uses it to create the DNS name. Without it, leave `CLOUDFLARE_API_TOKEN` empty: there is no DNS name and every `http://staging.demo.rjouhann.net` below is the instance's IP instead (`make url` prints it).
5. **Write your settings.** `local.mk` is git-ignored. `local.mk.example` explains each line.
   ```bash
   cp local.mk.example local.mk
   ```
   Set `AWS_PROFILE`, `AWS_REGION` (if yours is not eu-north-1) and, if you use DNS, `CLOUDFLARE_API_TOKEN`. `TF_STATE_BUCKET` comes next.
6. **Create the state bucket (once).** It is private, versioned, and named `infra101-tfstate-<account id>`. Running it again is safe.
   ```bash
   make state-bucket
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   b=infra101-tfstate-$(aws sts get-caller-identity --query Account --output text)
   aws s3api create-bucket --bucket $b --region $AWS_REGION --create-bucket-configuration LocationConstraint=$AWS_REGION  # no LocationConstraint in us-east-1
   aws s3api put-bucket-versioning --bucket $b --versioning-configuration Status=Enabled
   aws s3api put-public-access-block --bucket $b --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
   aws s3api put-bucket-tagging --bucket $b --tagging 'TagSet=[{Key=project,Value=infra101}]'
   ```
   </details>

   **You should see:** `Created bucket infra101-tfstate-...` and `Set TF_STATE_BUCKET=infra101-tfstate-... in local.mk`. Put that name in `local.mk`.
7. **Initialize.** It connects each environment (`staging` and `prod`, one folder each under `terraform/envs/`) to your bucket.
   ```bash
   make init
   ```
   <details><summary>What make runs</summary>

   ```bash
   export AWS_PROFILE=<your profile> AWS_REGION=eu-north-1
   for e in staging prod; do
     (cd terraform/envs/$e && terraform init -upgrade -reconfigure -backend-config="bucket=$TF_STATE_BUCKET" -backend-config="region=$AWS_REGION")
   done
   ```
   </details>

   **You should see:** `Terraform has been successfully initialized!` twice, once per environment.

With Cloudflare, DNS names are `<env>.demo.rjouhann.net` (variable `domain` in `terraform/envs/staging/variables.tf`). For another domain, add
`export TF_VAR_domain = example.com` to `local.mk`. A fork that uses Cloudflare must set its own `domain` this way.

## The path

Each walkthrough has: a header, **Before you start**, **Steps** (compare with **You should see**), **Break it on
purpose**, **What just happened**, **In real life**, **Clean up** and **Check yourself**. Run commands from the repo
root. Small differences in output (times, IDs, IPs) are normal.

| Day | Step | What you learn | Time |
|---|---|---|---|
| 0 | [01a Terraform](01a-terraform.md) | Plan, apply, state, modules, destroy | 15 min |
| 0 | [01b OpenTofu](01b-opentofu.md) | The same steps with the open-source fork, and how they differ | 10 min |
| 0 | [02 Policy](02-policy.md) | Rules that stop a bad plan before it costs anything | 10 min |
| 1 | [03 Ansible](03-ansible.md) | Push a configuration over SSH | 15 min |
| 1 | [04 Puppet and Chef](04-puppet-chef.md) | Declare the state, and let agents correct it | 30 min |
| 1 | [05 Packer](05-packer.md) | Bake an image, replace servers | 15 min |
| 1 | [06 Kubernetes](06-kubernetes.md) | Containers, Helm and GitOps with Argo CD | 45 min |
| 2 | [07 Operate](07-operate.md) | Patch, scale, rotate a key | 25 min |
| 2 | [08 Drift, CI, secrets](08-drift-ci-secrets.md) | Detect drift, review plans in CI, keep secrets in Vault | 30 min |

Day 0 steps only plan or create empty infrastructure. Start with 01a.

## Cost and cleanup

> **Always run `make down` when you finish a step.** A running machine costs money, a destroyed one costs nothing.
> Use the same `TOOL` for `down` as for `deploy`.

- t3.micro costs about 1 US cent per hour. t3.small (Kubernetes) about 2.
- Baked images (step 05) keep costing a little until you run `make image-clean`.
- Check that nothing is left:
  ```bash
  export AWS_PROFILE=<your profile>
  aws ec2 describe-instances --region <your Region> \
    --filters Name=tag:project,Values=infra101 Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name]' --output table
  ```
  **You should see:** an empty table or no output. Any row is a machine still running: destroy it.
- Check for leftover images:
  ```bash
  aws ec2 describe-images --region <your Region> --owners self --filters Name=tag:role,Values=web-image \
    --query 'Images[].ImageId' --output text
  ```

## If the page does not load

1. **Try the IP.** `grep HOST_IP hosts/staging.env`, then open `http://<that IP>/`. If it works, the server is fine
   and the problem is DNS (next point). If it does not, the server is not configured yet: Day 0 alone (`make up`)
   serves nothing, run `make configure` or `make deploy`.
2. **DNS right after a redeploy.** `make down` deleted the record, and your Mac or router still caches "this name does
   not exist" for a few minutes, even once the record is back. Check the real record:
   ```bash
   dig +short staging.demo.rjouhann.net @1.1.1.1
   ```
   **You should see:** the same IP as in `hosts/staging.env`. Then clear the Mac's cache (it asks for your password):
   ```bash
   sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder
   ```
   If it still fails, your router holds the old answer: use the IP for a few minutes.

## Glossary

| Term | Meaning |
|---|---|
| **Idempotent** | Running it twice gives the same result as once |
| **Desired state** | You describe how things should be. The tool works out what to do |
| **Push / pull** | You run the tool and it reaches the machine / the machine fetches its own configuration |
| **State** | Terraform's record of what it built. Here it lives in S3 |
| **Module** | A reusable folder of Terraform code. Each environment calls the same module `web` |
| **Plan** | A preview of changes. Nothing is touched |
| **Drift** | Real infrastructure no longer matches the code |
| **Immutable** | You never change a running server: you build a new image and replace it |
| **GitOps** | Desired state lives in Git and the cluster pulls it |
| **Policy as code** | Rules written as files and checked automatically |
| **OIDC** | A CI job gets short-lived AWS credentials, with no stored key |

Next: [01a Terraform](01a-terraform.md).
