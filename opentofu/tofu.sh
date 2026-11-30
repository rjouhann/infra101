#!/usr/bin/env bash
# Runs `tofu <args>` in terraform/ without touching Terraform's lock file.
# Both tools use terraform/.terraform.lock.hcl but record providers under different registry names,
# so OpenTofu keeps its own copy (.terraform.lock.tofu.hcl). We swap it in for the run, then swap back.
cd "$(dirname "$0")/../terraform" || exit 1
cp .terraform.lock.hcl .lock.terraform.bak 2>/dev/null
restore() {
  cp .terraform.lock.hcl .terraform.lock.tofu.hcl 2>/dev/null          # keep what tofu wrote
  if [ -f .lock.terraform.bak ]; then mv .lock.terraform.bak .terraform.lock.hcl; else rm -f .terraform.lock.hcl; fi
}
trap restore EXIT
trap 'exit 130' INT TERM
if [ -f .terraform.lock.tofu.hcl ]; then cp .terraform.lock.tofu.hcl .terraform.lock.hcl; else rm -f .terraform.lock.hcl; fi
printf "+ cd terraform && tofu %s   (with OpenTofu's own lock file swapped in for the run)\n" "$*" >&2
tofu "$@"
