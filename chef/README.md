# Chef

Chef is a configuration management tool: you describe what a server should look like (nginx installed and running,
this page in place) and Chef makes it so. In this lab it does the same job as Ansible (`ansible/`).

## The pieces

- A **cookbook** is a folder with everything for one job. Ours is `cookbooks/webserver/`.
- A **recipe** (`recipes/default.rb`) is a list of **resources**: `package`, `remote_file`, `template`, `service`.
  Each resource describes one thing that should be true, not the commands to get there.
- **Attributes** (`attributes/default.rb`) are the settings. `run.sh` overrides them with the values Terraform wrote
  to `hosts/<env>.env`. A **template** (`templates/config.json.erb`) fills `config.json` from them.
- A recipe is Ruby code run **in the order written**, top to bottom. Puppet works differently: you declare
  resources and their dependencies, and Puppet works out the order itself.
- `notifies` lets one resource trigger another: if the page changes, nginx is reloaded (see the recipe).

## Chef server or local mode

Normally many machines run the Chef client, which downloads its cookbooks from a central **Chef server**. This lab
uses **local mode** (chef-zero): `run.sh` copies the cookbook to the instance over SSH and runs the client there, with
no server at all. The client reads `client.rb` (where the cookbooks are) and `node.json` (the settings and the
run list, here `recipe[webserver]`).

## Idempotence

Chef checks the current state before acting and only changes what differs. The last line of a run says so:
the first run ends with `6/6 resources updated` (five resources plus the nginx reload they trigger), a second run with
`0/5 resources updated`. The counts differ because the reload of nginx, triggered by the page change, counts as an extra update only on the first run. Running Chef twice is safe.

## Cinc instead of Chef

The official Chef Infra Client needs a licence for most uses. **Cinc** is the free community build of the same
open-source code (the command is `cinc-client`), so that is what the lab installs. Chef is developed by Progress,
which bought it in 2020, and is still used for managing large fleets of servers.

On Amazon Linux 2023 the install works with the Cinc install script, which downloads a native RPM:
`curl -L https://omnitruck.cinc.sh/install.sh | sudo bash -s -- -P cinc -v 18` (installed version 18.11).
`run.sh` does this once, only if `cinc-client` is missing.

## Run it

```bash
make deploy ENV=staging TOOL=chef      # terraform apply, then chef/run.sh staging
make configure ENV=staging TOOL=chef   # run Chef again: 0 resources updated
make down ENV=staging TOOL=chef        # destroy when done
```

## Exercise

Change the colour: in `terraform/variables.tf` the accent is set per environment and ends up in `LAB_ACCENT`. To see
Chef react without touching Terraform, edit `LAB_ACCENT` in `hosts/staging.env` (for example `#2BB673`) and run
`make configure ENV=staging TOOL=chef`. Only the `template[config.json]` resource reports an update, and the
page accent changes after a refresh.
