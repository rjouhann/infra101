# Chef

Chef describes what a server should look like (nginx running, this page in place) and makes it so. Here it does the same job as Ansible.

## The pieces

- **Cookbook**: a folder for one job. Ours is `cookbooks/webserver/`.
- **Recipe** (`recipes/default.rb`): a list of **resources** (`package`, `remote_file`, `template`, `service`). Each says what should be true, not the commands.
- **Attributes** (`attributes/default.rb`): the settings. `run.sh` overrides them with the values Terraform wrote to `hosts/<env>.env`. A **template** (`templates/config.json.erb`) fills `config.json` from them.
- A recipe is Ruby run **in the order written**. Puppet instead declares resources and dependencies, and works out the order.
- `notifies` lets one resource trigger another: if the page changes, nginx reloads.

## Chef server or local mode

Normally many machines run the Chef client, which downloads cookbooks from a **Chef server**. This lab uses **local mode** (chef-zero): `run.sh` copies the cookbook to the instance over SSH and runs the client there, with no server. The client reads `client.rb` (where the cookbooks are) and `node.json` (the settings and the run list, here `recipe[webserver]`).

## Idempotence

Chef checks state before acting. The last line of a run shows it: the first run ends with `6/6 resources updated` (five resources plus the nginx reload they trigger), a second run with `0/5 resources updated`. The reload only happens when the page changed, so it counts only on the first run.

## Cinc instead of Chef

The official Chef Infra Client needs a licence for most uses. **Cinc** is the free community build of the same open-source code (command `cinc-client`), so the lab installs it. Progress bought Chef in 2020 and it is still used for large fleets.

On Amazon Linux 2023, the Cinc install script downloads a native RPM: `curl -L https://omnitruck.cinc.sh/install.sh | sudo bash -s -- -P cinc -v 18` (installed version 18.11). `run.sh` does this once, only if `cinc-client` is missing.

## Run it

```bash
make deploy ENV=staging TOOL=chef      # terraform apply, then chef/run.sh staging
make configure ENV=staging TOOL=chef   # run Chef again: 0 resources updated
make down ENV=staging TOOL=chef        # destroy when done
```

## Exercise

The accent is set per environment in `terraform/envs/<env>/main.tf` and ends up in `LAB_ACCENT`. To see Chef react without Terraform, edit `LAB_ACCENT` in `hosts/staging.env` (for example `#2BB673`) and run `make configure ENV=staging TOOL=chef`. Only `template[config.json]` reports an update, and the accent changes after a refresh.

Walkthrough: [learn/04-puppet-chef.md](../learn/04-puppet-chef.md).
