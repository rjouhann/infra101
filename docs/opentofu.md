# OpenTofu

OpenTofu is the open-source (MPL 2.0) fork of Terraform. It reads the same code and runs the same commands.

```
brew install opentofu
make init BIN=tofu
make plan ENV=prod BIN=tofu
```

Use one tool at a time. `make init BIN=tofu` switches the environment folders (`terraform/envs/*`) to OpenTofu, and `make init` switches back to Terraform. The state is kept apart (`tofu/<env>/` for OpenTofu, `<env>/` for Terraform). If you forget to init, `plan` fails with an init error. While you are on OpenTofu, `git status` shows `terraform/envs/*/.terraform.lock.hcl` modified (OpenTofu's registry entries): that is expected, and `make init` with Terraform restores it (or run `git checkout terraform/envs`).

Steps and the Terraform vs OpenTofu comparison: [learn/01b-opentofu.md](../learn/01b-opentofu.md).
