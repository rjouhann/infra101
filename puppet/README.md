# Puppet

Puppet describes the state a server should be in (this package installed, this file with this content, this service running) and makes it so. Created in 2005, it still keeps fleets of long-lived servers consistent in banks, telecoms and other large estates, often next to Terraform.

## Pull or push, server or not

Classically Puppet **pulls**: an agent on every server asks a central Puppet server for its catalog (the compiled list of resources) every 30 minutes and corrects drift. Ansible **pushes** over SSH from your laptop. This lab uses **masterless** `puppet apply`: `run.sh` copies the code to the instance over SSH and runs Puppet there, with no server. It is the simplest way to learn the language.

## How it works

- **Declarative resources.** `package`, `file` and `service` in `modules/webserver/manifests/init.pp` say what should be true, not which commands to run.
- **Order from dependencies.** Puppet builds a graph from `require` (A before B) and `notify` (A before B, and restart B if A changed). Here the package comes before the files and the service.
- **Idempotence.** Puppet acts only when reality differs. The first run reports changes, a second run reports none (the `Changes:` section is empty).
- **Facts.** Values about the machine (OS, IP, memory) that manifests read as `$facts[...]`. The lab adds its own from `hosts/<env>.env` as `FACTER_*` environment variables, and `manifests/site.pp` passes them to the class as parameters.
- **Modules and the Forge.** A module is a folder of manifests and templates (`modules/webserver`). The Puppet Forge hosts thousands of ready-made ones.
- **Templates.** `config.json.epp` is an EPP template: typed parameters at the top, `<%= $name %>` placeholders in the body.

## OpenVox instead of Puppet

Perforce, which owns Puppet, stopped publishing free packages. The lab installs **OpenVox**, the open-source community build from Vox Pupuli. It provides the same `puppet` command and runs the same code. On Amazon Linux 2023 it installs from the el-9 repository RPM at `yum.voxpupuli.org` (`openvox8-release-el-9`, then the `openvox-agent` package).

## Run it

```bash
make deploy ENV=prod TOOL=puppet      # terraform apply, then puppet/run.sh prod
make configure ENV=prod TOOL=puppet   # run only Puppet again: no changes expected
make down ENV=prod TOOL=puppet        # destroy when done
```

## Exercise

1. Open `http://prod.demo.rjouhann.net/config.json` and note the `accent`.
2. Change `accent` for `prod` in `locals.environments` in `terraform/variables.tf` and run `make up ENV=prod TOOL=puppet`. Terraform rewrites `hosts/prod.env` and changes nothing on the instance.
3. Run `make configure ENV=prod TOOL=puppet`. Puppet lists one change, on `config.json`. Reload the page: the snake has a new colour.

## On a schedule

`make puppet-agent ENV=prod` installs a systemd timer that re-runs `puppet apply` every 2 minutes and puts back anything changed by hand. See [learn/04-puppet-chef.md](../learn/04-puppet-chef.md).

Walkthrough: [learn/04-puppet-chef.md](../learn/04-puppet-chef.md).
