# CI: Terraform in GitHub Actions

Two workflows in `.github/workflows/`. They cover Terraform only: Ansible, Puppet and Chef need SSH to the
instance, so they stay a local `make configure`.

## Plan on every pull request (`terraform.yml`)

Open a pull request that touches `terraform/`, `policy/` or `app/` and, for staging and prod, CI runs
`fmt`, `validate`, `plan` and the policy rules (`policy/*.rego`, via conftest). It then posts one comment per
environment with the plan summary and the policy result, and fails if a rule says deny. Nothing is applied.

This is what infrastructure teams do all day: the change is reviewed together with its plan, so the reviewer sees
what will happen to the real infrastructure, not only the code diff. Atlantis, HCP Terraform, Spacelift and env0
sell the same idea with more features (apply by comment, approvals, cost estimates).

## Apply by hand, with approval

Actions tab > terraform > Run workflow: pick `env`, `action` (plan, apply or destroy) and `tool`. Apply runs the
saved plan with `-auto-approve`, because the approval already happened before the run. For `prod` the job waits for
a reviewer through the GitHub environment `production`. There is no apply on merge, on purpose.

## No stored AWS key: OIDC

A long-lived access key in a GitHub secret can leak and never expires. With OIDC, each run gets a short-lived token
from GitHub and trades it for temporary AWS credentials (1 hour) by assuming the role `tf-lab-github`. The role
only trusts this repository. The only stored secret left is the Cloudflare token.

## Drift (`drift.yml`)

Drift is when the real infrastructure no longer matches the code: someone clicked in the console, or something
outside Terraform changed. Every day at 06:00 UTC, each environment that has resources gets a
`terraform plan -detailed-exitcode`: exit 0 means no drift, 2 means drift (an issue "Drift in <env>" is opened or
updated), 1 means an error (the job fails). When the drift is gone, the issue is closed. Locally: `make drift ENV=prod`.

## One-time setup

1. With an admin AWS session, create the GitHub OIDC provider (`token.actions.githubusercontent.com`, audience
   `sts.amazonaws.com`) and a role that trusts only `repo:<owner>/<repo>:*`, with the lab's EC2 and state-bucket
   permissions. Keep the script that does it outside this repo. Note the role ARN.
2. `gh variable set AWS_ROLE_ARN --body '<the ARN>'`
3. `gh variable set TF_STATE_BUCKET --body '<your state bucket>'`
4. `gh secret set CLOUDFLARE_API_TOKEN`
5. Settings > Environments > New environment `production` > Required reviewers: add yourself.
6. Push the repository. Nothing runs on GitHub until then.

Notes: the role only reaches the state bucket names the policy allows. Pull requests from forks get no secrets, so
their plans fail: this lab expects branches in the same repository.
