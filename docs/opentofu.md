# OpenTofu

OpenTofu is the open-source (MPL 2.0) fork of Terraform. It reads the same code and runs the same commands.

```
brew install opentofu
make init BIN=tofu
make plan ENV=prod BIN=tofu
```

`BIN=tofu` keeps the tools apart: state under `terraform-ansible-demo/tofu-env/`, provider cache in `terraform/.terraform-tofu/`, and its own lock file `terraform/.terraform.lock.tofu.hcl` (swapped in by `opentofu/tofu.sh` for each run). Don't run Terraform at the same moment as a `BIN=tofu` command.

Steps and the Terraform vs OpenTofu comparison: [learn/01b-opentofu.md](../learn/01b-opentofu.md).
