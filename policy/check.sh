#!/usr/bin/env bash
# Usage: ./policy/check.sh <staging|prod>
# Plans the environment (nothing is applied), converts the plan to JSON, and checks it against policy/*.rego.
# Expects AWS_PROFILE and CLOUDFLARE_API_TOKEN exported (`make policy` does it). Exit code = conftest's.
set -euo pipefail

env_name="${1:?usage: $0 <staging|prod>}"
policy_dir="$(cd "$(dirname "$0")" && pwd)"
out_dir="$policy_dir/.out"          # git-ignored (see policy/.gitignore)
mkdir -p "$out_dir"

cd "$policy_dir/../terraform"
# TF_WORKSPACE picks the workspace for these commands only, without changing the selected one.
export TF_WORKSPACE="$env_name"
# The plan binary is only an intermediate file: `terraform show -json` turns it into readable JSON.
terraform plan -input=false -lock-timeout=5m -out="$out_dir/tfplan" >/dev/null
terraform show -json "$out_dir/tfplan" > "$out_dir/plan.json"

# deny -> exit 1, warn -> printed only.
conftest test --policy "$policy_dir" "$out_dir/plan.json"
