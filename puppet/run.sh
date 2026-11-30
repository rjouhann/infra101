#!/usr/bin/env bash
# Configure the instance of one environment with Puppet, masterless: copy the code
# over SSH, install the agent once, then run `puppet apply` on the instance.
# Usage (from the repo root): ./puppet/run.sh <env>
set -euo pipefail

ENV_NAME="${1:?usage: puppet/run.sh <env>}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO/hosts/$ENV_NAME.env"   # HOST_IP, SSH_USER, SSH_KEY, LAB_* ...
. "$REPO/lib/run.sh"             # show, run, show_ssh: print each command with a "+ " prefix

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new
          -o UserKnownHostsFile="$REPO/puppet/.known_hosts" -o ConnectTimeout=5)
remote() { show_ssh "$@"; ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }
remote_q() { ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }   # no printing: used while retrying

# The instance may still be booting: retry for about 5 minutes.
echo "puppet: waiting for SSH on $HOST_IP"
show_ssh true "(retried every 5 seconds)"
for i in $(seq 1 60); do
  remote_q true 2>/dev/null && break
  [ "$i" = 60 ] && { echo "puppet: SSH not reachable" >&2; exit 1; }
  sleep 5
done

# Copy the Puppet code and the page to /opt/puppet-lab (not /tmp: it is emptied at reboot).
# The scheduled agent (puppet/agent.sh) runs from this same folder.
remote 'sudo mkdir -p /opt/puppet-lab && sudo chown "$USER" /opt/puppet-lab && rm -rf /opt/puppet-lab/*'
run scp -q -r "${SSH_OPTS[@]}" "$REPO/puppet/manifests" "$REPO/puppet/modules" \
  "$REPO/app/index.html" "$SSH_USER@$HOST_IP:/opt/puppet-lab/"

# The facts that manifests/site.pp reads, kept in a file so the scheduled runs see them too.
# FACTER_* variables become facts. Values are single-quoted: systemd and the shell both read that.
remote "cat > /opt/puppet-lab/facts.env" <<FACTS
FACTER_lab_env='$LAB_ENV'
FACTER_lab_fqdn='$LAB_FQDN'
FACTER_lab_accent='$LAB_ACCENT'
FACTER_lab_instance_id='$LAB_INSTANCE_ID'
FACTER_lab_instance_type='$LAB_INSTANCE_TYPE'
FACTER_lab_region='$LAB_REGION'
FACTER_lab_deployed_at='$LAB_DEPLOYED_AT'
FACTS

# Install the agent once. OpenVox is the community build of Puppet (same `puppet` command).
INSTALL_AGENT='
command -v puppet >/dev/null && exit 0
sudo dnf install -y https://yum.voxpupuli.org/openvox8-release-el-9.noarch.rpm
sudo dnf install -y openvox-agent
'
remote "$INSTALL_AGENT"

# Run Puppet once now, with the facts from that file.
remote "set -a; . /opt/puppet-lab/facts.env; set +a; sudo --preserve-env env PATH=/opt/puppetlabs/bin:\$PATH \
  puppet apply --summarize --detailed-exitcodes --modulepath=/opt/puppet-lab/modules /opt/puppet-lab/manifests/site.pp" \
  || { rc=$?; [ "$rc" = 2 ] || exit "$rc"; }   # exit code 2 only means "changes were applied"
