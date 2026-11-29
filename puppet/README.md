# Puppet

Puppet is a configuration management tool: you describe the state a server should be in (this package installed, this file with this content, this service running) and Puppet makes it so. It was created in 2005 and is still widely used to keep fleets of long-lived servers consistent, in banks, telecoms and other large estates, often next to Terraform, which creates the servers.

## Pull or push, server or not

Classically Puppet works by **pull**: an agent on every server asks a central Puppet server for its catalog (the compiled list of resources) every 30 minutes and corrects any drift. Ansible, by contrast, **pushes** over SSH from your laptop. This lab uses neither setup in full: it runs **masterless** `puppet apply`. `run.sh` copies the code to the instance over SSH and runs the Puppet agent locally there, with no server involved. It is the simplest way to learn the language.

## How it works

- **Resources are declarative.** `package`, `file` and `service` in `modules/webserver/manifests/init.pp` say what should be true, not which commands to run.
- **Order comes from dependencies, not from the file.** Puppet builds a graph from `require` (A before B) and `notify` (A before B, and restart B if A changed). Here the package comes before the files and the service.
- **Idempotence.** Puppet only acts when reality differs from the description. The first run reports changes; a second run reports none (the `Changes:` section of the summary is empty).
- **Facts.** Facts are values about the machine (OS, IP, memory) that manifests can read as `$facts[...]`. This lab adds its own facts from `hosts/<env>.env` as `FACTER_*` environment variables, then `manifests/site.pp` passes them to the class as parameters.
- **Modules and the Forge.** A module is a folder of manifests and templates (`modules/webserver`). The Puppet Forge hosts thousands of ready-made modules.
- **Templates.** `config.json.epp` is an EPP template: typed parameters at the top, `<%= $name %>` placeholders in the body.

## OpenVox instead of Puppet

Perforce, which owns Puppet, stopped publishing free packages. This lab installs **OpenVox**, the community build from Vox Pupuli: it is open source, installs the same `puppet` command and runs the same code. It installs on Amazon Linux 2023 from the el-9 repository RPM at `yum.voxpupuli.org` (`openvox8-release-el-9`, then the `openvox-agent` package), so no fallback was needed.

## Run it

```bash
make deploy ENV=prod TOOL=puppet      # terraform apply, then puppet/run.sh prod
make configure ENV=prod TOOL=puppet   # run only Puppet again: no changes expected
make down ENV=prod TOOL=puppet        # destroy when you are done
```

## Exercise

1. Open `http://prod.demo.rjouhann.net/config.json` and note the `accent`.
2. Change `accent` for `prod` in `locals.environments` in `terraform/variables.tf` and run `make up ENV=prod TOOL=puppet`. Terraform rewrites `hosts/prod.env` and changes nothing on the instance.
3. Run `make configure ENV=prod TOOL=puppet`. The output lists a single change, on `config.json`; the page and the service are untouched. Reload the page: the snake has a new colour.

## On a schedule

`make puppet-agent ENV=prod` installs a systemd timer that re-runs the same `puppet apply` every 2 minutes and puts back anything changed by hand. See [learn/13-puppet-agent.md](../learn/13-puppet-agent.md).
