#!/usr/bin/env bash
# Install the "agent": a systemd timer on the instance that runs the same `puppet apply` every 2 minutes.
# Run it after `make deploy ... TOOL=puppet` (that copied the code to /opt/puppet-lab and installed Puppet).
# Usage (from the repo root): ./puppet/agent.sh <env>
set -euo pipefail

ENV_NAME="${1:?usage: puppet/agent.sh <env>}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO/hosts/$ENV_NAME.env"   # HOST_IP, SSH_USER, SSH_KEY ...
. "$REPO/lib/run.sh"             # show, run, show_ssh: print each command with a "+ " prefix

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new
          -o UserKnownHostsFile="$REPO/puppet/.known_hosts" -o ConnectTimeout=5)
remote() { show_ssh "$@"; ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }

# The code must already be there: no code, nothing for the timer to apply.
remote 'test -f /opt/puppet-lab/facts.env' \
  || { echo "puppet-agent: run 'make deploy ENV=$ENV_NAME TOOL=puppet' first" >&2; exit 1; }

# Copy the two unit files, install them, start the timer now and at every boot.
run scp -q "${SSH_OPTS[@]}" "$REPO"/puppet/agent/puppet-apply.* "$SSH_USER@$HOST_IP:/tmp/"
remote 'sudo mv /tmp/puppet-apply.service /tmp/puppet-apply.timer /etc/systemd/system/ \
  && sudo systemctl daemon-reload && sudo systemctl enable --now puppet-apply.timer'

echo "puppet-agent: timer installed on $HOST_IP. Next runs:"
remote 'systemctl list-timers puppet-apply.timer --no-pager'
echo "Watch it:  make ssh ENV=$ENV_NAME   then   sudo journalctl -u puppet-apply -f"
