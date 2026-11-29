# OpenTofu

OpenTofu is a fork of Terraform. In 2023 HashiCorp moved Terraform from an open-source licence (MPL) to the Business Source License (BSL), which restricts some commercial use. The community forked the last open version. OpenTofu now lives at the Linux Foundation under the MPL.

**Mostly compatible**: same language (`.tf`), providers and commands (`tofu init/plan/apply`). Both tools read the same code.

**Differences**
- OpenTofu has built-in state encryption. Terraform has none.
- It uses its own provider registry (registry.opentofu.org), not registry.terraform.io.
- Each project adds features over time, so newer syntax may work in only one.

## Run it here
```
brew install opentofu
make init BIN=tofu
make plan ENV=prod BIN=tofu
```
`BIN=tofu` keeps the tools apart. State lives under `terraform-ansible-demo/tofu-env/` (Terraform uses `.../env/`), and the provider cache is in `terraform/.terraform-tofu/`.

Both tools use `terraform/.terraform.lock.hcl` but record providers under different registry names. So OpenTofu keeps its own copy in `terraform/.terraform.lock.tofu.hcl`. `opentofu/tofu.sh` swaps it in for each run and puts Terraform's back, so you never switch by hand. Don't run Terraform at the same moment as a `BIN=tofu` command.

Walkthrough: [learn/11-opentofu.md](../learn/11-opentofu.md).
