#!/usr/bin/env bash
# Configure the instance of <env> with Chef, in "local mode" (no Chef server): we copy the cookbook to
# the instance and run the client there. We use Cinc Client, the free community build of Chef Infra Client.
# Usage (from the repo root): ./chef/run.sh staging
set -euo pipefail

ENV_NAME="${1:?usage: chef/run.sh <env>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/hosts/$ENV_NAME.env"        # HOST_IP, SSH_USER, SSH_KEY, LAB_*
source "$ROOT/lib/run.sh"                 # show, run, show_ssh: print each command with a "+ " prefix

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$ROOT/chef/.known_hosts")
remote() { show_ssh "$@"; ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }
remote_q() { ssh "${SSH_OPTS[@]}" "$SSH_USER@$HOST_IP" "$@"; }   # no printing: used while retrying

# 1. A freshly launched instance may still be booting: retry SSH for up to 5 minutes.
echo "Waiting for SSH on $HOST_IP ..."
show_ssh true "(retried every 5 seconds)"
for _ in $(seq 60); do
  remote_q true 2>/dev/null && break
  sleep 5
done
remote_q true

# 2. Copy the cookbook and the page to the instance.
show "tar -C . -cf - chef/cookbooks app/index.html | ssh ... (unpack in /tmp/chef-lab)"
COPYFILE_DISABLE=1 tar -C "$ROOT" -cf - chef/cookbooks app/index.html | remote '
  sudo rm -rf /tmp/chef-lab && mkdir -p /tmp/chef-lab && tar -C /tmp/chef-lab -xf - &&
  mv /tmp/chef-lab/app/index.html /tmp/chef-lab/index.html'

# 3. Install the client once. The Cinc install script detects Amazon Linux 2023 and downloads a native
#    RPM; -P cinc picks the free Cinc build and -v 18 the current major version (see chef/README.md).
remote 'command -v cinc-client >/dev/null || curl -fsSL https://omnitruck.cinc.sh/install.sh | sudo bash -s -- -P cinc -v 18'

# 4. client.rb tells Chef where the cookbooks are; node.json holds the settings and the run list.
remote 'cat > /tmp/chef-lab/client.rb' <<RB
local_mode true
cookbook_path '/tmp/chef-lab/chef/cookbooks'
node_name '$LAB_ENV'
chef_license 'accept'
RB
remote 'cat > /tmp/chef-lab/node.json' <<JSON
{
  "webserver": {
    "env": "$LAB_ENV",
    "fqdn": "$LAB_FQDN",
    "instance_id": "$LAB_INSTANCE_ID",
    "instance_type": "$LAB_INSTANCE_TYPE",
    "region": "$LAB_REGION",
    "accent": "$LAB_ACCENT",
    "tool": "chef",
    "deployed_at": "$LAB_DEPLOYED_AT"
  },
  "run_list": ["recipe[webserver]"]
}
JSON

# 5. Run it. The last lines say "Chef Infra Client Run complete ... x/y resources updated".
remote 'cd /tmp/chef-lab && sudo cinc-client --local-mode --config /tmp/chef-lab/client.rb -j /tmp/chef-lab/node.json'

echo "Open http://$HOST_IP ($LAB_ENV, chef)"
