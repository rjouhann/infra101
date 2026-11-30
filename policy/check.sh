#!/usr/bin/env bash
# Usage: ./policy/check.sh <staging|prod>
# Plans the environment (nothing is applied), converts the plan to JSON, and checks it against policy/*.rego.
# Expects AWS_PROFILE and CLOUDFLARE_API_TOKEN exported (`make policy` does it). Exit code = conftest's.
set -euo pipefail

env_name="${1:?usage: $0 <staging|prod>}"
policy_dir="$(cd "$(dirname "$0")" && pwd)"
out_dir="$policy_dir/.out"          # git-ignored (see policy/.gitignore)
mkdir -p "$out_dir"

. "$policy_dir/../lib/run.sh"      # show, run: print each command with a "+ " prefix
cd "$policy_dir/../terraform/envs/$env_name"   # each environment is a folder with its own state
show "cd terraform/envs/$env_name"
# The plan binary is only an intermediate file: `terraform show -json` turns it into readable JSON.
run terraform plan -input=false -lock-timeout=5m -out="$out_dir/tfplan" >/dev/null
show "terraform show -json $out_dir/tfplan > $out_dir/plan.json"
terraform show -json "$out_dir/tfplan" > "$out_dir/plan.json"

# deny -> exit 1, warn -> printed only.
run conftest test --policy "$policy_dir" "$out_dir/plan.json"
