# 13. Puppet agent on a schedule

> **You will learn:** how a server that checks in every few minutes puts back anything changed by hand. This is the "pull and correct" behaviour that makes Puppet different from a tool you run when you remember to.
> **Time:** about 15 minutes · **Cost:** about 1 cent per hour (t3.micro) · **Creates in AWS:** one t3.micro instance, a security group, a key pair, and a Cloudflare record (the same as step 02)

## Before you start
- The one-time setup in [00 Start here](00-start-here.md). Step [02 Puppet](02-puppet.md) is useful background but not required.
- Reference: [puppet/README.md](../puppet/README.md).
- Nothing else to install: Puppet runs on the instance.

## Steps
1. **Deploy the Puppet instance.** This creates the server and runs `puppet apply` once, from code copied to `/opt/puppet-lab` on the instance.
   ```bash
   make deploy ENV=staging TOOL=puppet
   ```
   **You should see:** a Puppet summary ending in `Changes: Total: 4`, and the page at `make url ENV=staging`.
2. **Install the schedule.** A systemd timer is a cron-like clock built into Linux. This one starts the same `puppet apply` every 2 minutes and logs to the journal.
   ```bash
   make puppet-agent ENV=staging
   ```
   **You should see:** `Created symlink /etc/systemd/system/timers.target.wants/puppet-apply.timer` and `puppet-agent: timer installed on <ip>`.
3. **Open a shell on the server and watch the log.**
   ```bash
   make ssh ENV=staging
   sudo journalctl -u puppet-apply -f
   ```
   **You should see:** a run every 2 minutes, each ending with `Finished puppet-apply.service`. Leave this window open and use a second terminal for the next steps (or press Ctrl+C and look at the log again later).

## Break it on purpose
1. **Edit a file by hand.** In a shell on the server:
   ```bash
   echo '{"hacked": true}' | sudo tee /usr/share/nginx/html/config.json
   ```
   Reload `http://staging.demo.rjouhann.net/config.json` (or run `make url ENV=staging` for the address): it shows your edit. Wait at most 2 minutes and reload. It is back to normal, and the journal says:
   ```
   puppet[26654]: Notice: /Stage[main]/Webserver/File[/usr/share/nginx/html/config.json]/content: content changed '{sha256}c44e...' to '{sha256}26d4...'
   ```
   Nobody ran anything: the server corrected itself.
2. **Stop the web server.** `sudo systemctl stop nginx`, then reload the page: it fails. Within 2 minutes the journal shows `Service[nginx]/ensure: ensure changed 'stopped' to 'running'` and the page is back.
3. **Change the code, not the server.** On your laptop, change the accent of `staging` in `locals.environments` in `terraform/variables.tf`, then:
   ```bash
   make up ENV=staging TOOL=puppet          # rewrites hosts/staging.env, nothing changes on the server
   make configure ENV=staging TOOL=puppet   # copies the code and the new values to the server
   ```
   The timer only applies what is already on the server, so your edit does nothing until `make configure` copies it. `configure` also runs Puppet once, so the colour changes at once, and every later timer run keeps that colour. Put the old colour back the same way.

## What just happened
- Puppet describes a **desired state** (this file has this content, this service runs). Each run compares reality with it and fixes only what differs. A second run with nothing changed reports `Changes: Total: 0`.
- The timer made the run **repeat on its own**. That repetition is what turns a deployment tool into a drift-correcting one: a hand edit lives for at most one interval.
- The timer runs from the code that `make configure` copied to `/opt/puppet-lab`. That is why changing your laptop's code has no effect until you copy it: the server pulls from itself, not from your laptop.
- `puppet/agent/` holds the two systemd files, `puppet/agent.sh` installs them, and the facts they need are in `/opt/puppet-lab/facts.env`, written by `puppet/run.sh`.
- This is the same pull-and-correct idea as GitOps (step 06), applied to a server instead of a cluster.

## In real life
- A real setup has a **Puppet server**. Every agent contacts it, usually every 30 minutes, with a small random delay (a "splay") so thousands of agents do not arrive together.
- Agents and the server trust each other through **certificates**: each agent asks for one and an administrator (or an auto-sign rule) approves it. Here there is no server, so no certificates.
- The server **compiles a catalog** for each agent centrally, from the code and from the agent's facts. Here the agent compiles its own catalog from local files.
- **PuppetDB** stores the facts and reports of every run, so you can ask "which servers have not checked in for a day" or "which ones changed yesterday".
- The code reaches the server from **Git**, deployed by a tool such as r10k or Code Manager, one environment per branch. Here you copy a folder by hand.
- Teams often keep servers on a fixed schedule on purpose: changes go through a pull request, a merge, then every agent picks it up on its next run. That is the same review path as a Terraform plan on a pull request (step 08).

## Clean up
```bash
make down ENV=staging TOOL=puppet
```
**You should see:** `Destroy complete!`

## Check yourself
1. Why did the page come back by itself after you edited `config.json` by hand?
2. You change the accent in your local code. Why does the server not change until `make configure`?
3. What would a real Puppet server add that this lab does not have?

<details>
<summary>Answers</summary>

1. The timer started `puppet apply` again. Puppet saw that the file content differed from the description and rewrote it.
2. The timer applies the copy of the code that is on the server. Your laptop's folder is only copied by `make configure`.
3. Certificates for each agent, catalogs compiled centrally, PuppetDB for reports and facts, and code delivered from Git (r10k or Code Manager).
</details>

Next: [14 Day 2](14-day-2.md).
