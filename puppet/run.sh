#!/usr/bin/env bash
# Configure the instance of one environment with Puppet, masterless: copy the code
# over SSH, install the agent once, then run `puppet apply` on the instance.
# Usage (from the repo root): ./puppet/run.sh <env>
set -euo pipefail

ENV_NAME="${1:?usage: puppet/run.sh <env>}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO/hosts/$ENV_NAME.env"   # HOST_IP, SSH_USER, SSH_KEY, LAB_* ...

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new
          -o UserKnownHostsFile="$REPO/puppet/.known_hosts" -o ConnectTimeout=5)
remote() { ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }

# The instance may still be booting: retry for about 5 minutes.
echo "puppet: waiting for SSH on $HOST_IP"
for i in $(seq 1 60); do
  remote true 2>/dev/null && break
  [ "$i" = 60 ] && { echo "puppet: SSH not reachable" >&2; exit 1; }
  sleep 5
done

# Copy the Puppet code and the page.
remote 'rm -rf /tmp/puppet-lab && mkdir -p /tmp/puppet-lab'
scp -q -r "${SSH_OPTS[@]}" "$REPO/puppet/manifests" "$REPO/puppet/modules" \
  "$REPO/app/index.html" "$SSH_USER@$HOST_IP:/tmp/puppet-lab/"

# Install the agent once. OpenVox is the community build of Puppet (same `puppet` command).
INSTALL_AGENT='
command -v puppet >/dev/null && exit 0
sudo dnf install -y https://yum.voxpupuli.org/openvox8-release-el-9.noarch.rpm
sudo dnf install -y openvox-agent
'
remote "$INSTALL_AGENT"

# Run Puppet. FACTER_* variables become facts that manifests/site.pp reads.
remote "sudo env PATH=/opt/puppetlabs/bin:\$PATH \
  FACTER_lab_env='$LAB_ENV' FACTER_lab_fqdn='$LAB_FQDN' FACTER_lab_accent='$LAB_ACCENT' \
  FACTER_lab_instance_id='$LAB_INSTANCE_ID' FACTER_lab_instance_type='$LAB_INSTANCE_TYPE' \
  FACTER_lab_region='$LAB_REGION' FACTER_lab_deployed_at='$LAB_DEPLOYED_AT' \
  puppet apply --summarize --detailed-exitcodes --modulepath=/tmp/puppet-lab/modules /tmp/puppet-lab/manifests/site.pp" \
  || { rc=$?; [ "$rc" = 2 ] || exit "$rc"; }   # exit code 2 only means "changes were applied"
