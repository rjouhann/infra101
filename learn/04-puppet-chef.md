# 04. Puppet and Chef: declare the state, let the tool keep it

Day 1: configure. You need a server from 01a (`make deploy` creates it for you).

> **You will learn:** declaring a desired state (Puppet), ordered Ruby recipes (Chef), and an agent timer that undoes hand edits.
> **Time:** about 25 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** 1 EC2 instance, a security group, a key pair, a DNS record (one at a time)

## Before you start
- Step [03 Ansible](03-ansible.md) done, and `make down` run for it. Nothing to install locally.
- References: [puppet/README.md](../puppet/README.md), [chef/README.md](../chef/README.md).

## Steps
### Puppet
1. **Deploy with Puppet.**
   ```bash
   make deploy ENV=staging TOOL=puppet
   ```
   <details><summary>What make runs</summary>

   ```bash
   export TF_VAR_config_tool=puppet   # then terraform apply as in 01a; make configure then runs ./puppet/run.sh staging:
   . hosts/staging.env   # HOST_IP, SSH_USER, SSH_KEY, LAB_*
   scp -r puppet/manifests puppet/modules app/index.html $SSH_USER@$HOST_IP:/opt/puppet-lab/
   ssh $SSH_USER@$HOST_IP 'sudo dnf install -y openvox-agent'   # once; the script first adds the OpenVox repo RPM
   ssh $SSH_USER@$HOST_IP 'set -a; . /opt/puppet-lab/facts.env; set +a; sudo --preserve-env env PATH=/opt/puppetlabs/bin:$PATH \
     puppet apply --modulepath=/opt/puppet-lab/modules /opt/puppet-lab/manifests/site.pp'   # facts.env holds FACTER_lab_* from the LAB_* values
   ```
   </details>

   **You should see:** `puppet: waiting for SSH on <ip>`, an agent install, then a Puppet summary listing the changes. `make url ENV=staging TOOL=puppet` shows the page, footer `puppet`.
2. **Read the code.**
   ```bash
   cat puppet/modules/webserver/manifests/init.pp
   ```
   **You should see:** `package`, two `file`, `service`. Each says what must be true, not how.
3. **Run it again.**
   ```bash
   make configure ENV=staging TOOL=puppet
   ```
   **You should see:** a summary with no changes.
4. **Install the schedule.** A systemd timer re-runs `puppet apply` every 2 minutes.
   ```bash
   make puppet-agent ENV=staging
   ```
   <details><summary>What make runs</summary>

   ```bash
   scp puppet/agent/puppet-apply.* $SSH_USER@$HOST_IP:/tmp/
   ssh $SSH_USER@$HOST_IP 'sudo mv /tmp/puppet-apply.* /etc/systemd/system/ && sudo systemctl daemon-reload \
     && sudo systemctl enable --now puppet-apply.timer'   # runs the same puppet apply every 2 minutes
   ```
   </details>

   **You should see:** `puppet-agent: timer installed on <ip>`.
5. **Watch the log.**
   ```bash
   make ssh ENV=staging
   sudo journalctl -u puppet-apply -f
   ```
   **You should see:** a run every 2 minutes, each ending with `Finished puppet-apply.service`.

**Break Puppet now.** Press Ctrl+C, then edit a file by hand:
```bash
echo '{"hacked": true}' | sudo tee /usr/share/nginx/html/config.json
```
Reload `/config.json`: it shows your edit. Wait up to 2 minutes: it is back, and the journal says `content changed`. Also try `sudo systemctl stop nginx`: Puppet restarts it.

**Then change the code, not the server.** Change the `accent` of `staging` in `terraform/envs/staging/main.tf`, then `make up ENV=staging TOOL=puppet` and `make configure ENV=staging TOOL=puppet`. The timer only applies the copy already on the server, so nothing changes until `configure`. Put the old colour back the same way.

Then `exit`.

### Chef
6. **Switch to Chef.**
   ```bash
   make down ENV=staging TOOL=puppet
   make deploy ENV=staging TOOL=chef
   ```
   <details><summary>What make runs</summary>

   ```bash
   export TF_VAR_config_tool=chef   # terraform apply as in 01a, then ./chef/run.sh staging:
   . hosts/staging.env
   tar -cf - chef/cookbooks app/index.html | ssh $SSH_USER@$HOST_IP 'mkdir -p /tmp/chef-lab && tar -C /tmp/chef-lab -xf -'
   ssh $SSH_USER@$HOST_IP 'curl -fsSL https://omnitruck.cinc.sh/install.sh | sudo bash -s -- -P cinc -v 18'   # once
   ssh $SSH_USER@$HOST_IP 'cd /tmp/chef-lab && sudo cinc-client --local-mode --config client.rb -j node.json'   # client.rb and node.json are written from the LAB_* values
   ```
   </details>

   **You should see:** the Cinc client installing, then about `6/6 resources updated` (the nginx reload counts as one extra).
7. **Read the recipe.** Plain Ruby, run in the order written.
   ```bash
   cat chef/cookbooks/webserver/recipes/default.rb
   ```
   **You should see:** `package`, `remote_file`, `template`, `service`.
8. **Run it again.**
   ```bash
   make configure ENV=staging TOOL=chef
   ```
   **You should see:** `0/5 resources updated`.

## Break it on purpose
1. **Chef has no timer here.** Change `mode '0644'` of `config.json` in the recipe to `'0600'` and run `make configure ENV=staging TOOL=chef`: the footer disappears (nginx cannot read it). Revert and run it again.


## What just happened

| | Ansible | Puppet | Chef |
|---|---|---|---|
| Model | push over SSH | pull (agent) | pull (agent) |
| Agent on server | no | yes | yes |
| Language | YAML | Puppet DSL | Ruby |
| Order | as written | graph from `require` | as written |

- Puppet gets a description and works out the order. Chef runs Ruby in order. Both check state before acting, so a second run changes nothing.
- The lab runs both without a server (**masterless** Puppet with OpenVox, **local mode** Chef with Cinc). The commands are still `puppet` and `cinc-client`.
- The timer made Puppet repeat on its own. That is what turns a deploy tool into a drift-correcting one: a hand edit lives for at most one interval.

## In real life
- A real Puppet or Chef **server** holds the code and compiles each agent's catalog. Agents check in every 30 minutes, with a random delay, and trust the server through certificates.
- PuppetDB stores facts and reports: "which servers did not check in today?".
- Code comes from Git, one environment per branch. A change goes through a pull request, then every agent picks it up.
- Newer teams often bake images ([05](05-packer.md)) or use containers ([06](06-kubernetes.md)).
- Words to know: **catalog**, **fact**, **manifest**, **cookbook**, **run list**.

## Clean up
```bash
make down ENV=staging TOOL=chef
```
**You should see:** `Destroy complete!`

## Check yourself
1. Push or pull: how does each of Ansible, Puppet and Chef reach a server?
2. Why did the page come back by itself after you edited `config.json`?
3. Why does the order of blocks in `init.pp` not matter?

<details><summary>Answers</summary>

1. Ansible pushes over SSH. Puppet and Chef run an agent on the server that pulls and applies (here run locally).
2. The timer ran `puppet apply` again, saw the file differed from the description and rewrote it.
3. Puppet builds a graph from `require` and `notify`. Only those links set the order.
</details>

Next: [05 Packer](05-packer.md).
