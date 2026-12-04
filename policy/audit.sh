#!/usr/bin/env bash
# Usage: ./policy/audit.sh <staging|prod>
# Day 2 audit: checks the LIVE infrastructure against the same policy/*.rego rules that check.sh applies to a plan.
# A refresh-only plan makes Terraform read the real resources and update its picture of them. It never changes
# anything (the plan is never applied). The refreshed state is then checked with conftest.
# Needs jq (macOS has /usr/bin/jq). Expects AWS_PROFILE exported (`make audit` does it). Exit code = conftest's.
set -euo pipefail

env_name="${1:?usage: $0 <staging|prod>}"
policy_dir="$(cd "$(dirname "$0")" && pwd)"
out_dir="$policy_dir/.out"          # git-ignored (see policy/.gitignore)
mkdir -p "$out_dir"

. "$policy_dir/../lib/run.sh"      # show, run: print each command with a "+ " prefix
command -v jq >/dev/null || { echo "jq is needed (brew install jq)"; exit 1; }
cd "$policy_dir/../terraform/envs/$env_name"   # each environment is a folder with its own state
show "cd terraform/envs/$env_name"
# With nothing deployed there is nothing to audit (and a refresh-only plan would fail on the outputs).
if ! { terraform state list 2>/dev/null || true; } | grep -qv '\.data\.'; then
  echo "Nothing is deployed in $env_name: nothing to audit."
  exit 0
fi
# -refresh-only: compare the state with the real resources, ignore the code. The file is only an intermediate.
run terraform plan -refresh-only -input=false -lock-timeout=5m -out="$out_dir/audit.tfplan" >/dev/null
# prior_state of a refresh-only plan = the state after the refresh, so it shows the infrastructure as it is now.
show "terraform show -json $out_dir/audit.tfplan | jq '{values: .prior_state.values}' > $out_dir/state.json"
terraform show -json "$out_dir/audit.tfplan" | jq '{values: .prior_state.values}' > "$out_dir/state.json"

# deny -> exit 1, warn -> printed only.
run conftest test --policy "$policy_dir" "$out_dir/state.json"
