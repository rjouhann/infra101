#!/usr/bin/env bash
# Writes the lab's secrets into the dev Vault (KV v2 mounted at secret/).
# CLOUDFLARE_API_TOKEN is optional: when it is in the environment (make exports it from local.mk) it is stored too.
# It is passed to the container by name, so its value never appears on a command line or in the output.
set -euo pipefail
. "$(cd "$(dirname "$0")/.." && pwd)/lib/run.sh"   # show, run: print each command with a "+ " prefix
: "${CLOUDFLARE_API_TOKEN:=}"

v() { show docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token lab-vault vault "$@"; docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token -e CLOUDFLARE_API_TOKEN lab-vault vault "$@"; }

# api_token=- reads the value from stdin; here we pass it through the container's environment instead.
if [ -n "$CLOUDFLARE_API_TOKEN" ]; then
  show docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token -e CLOUDFLARE_API_TOKEN lab-vault vault kv put secret/lab/cloudflare api_token=\<masked\>
  docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token -e CLOUDFLARE_API_TOKEN lab-vault \
    sh -c 'vault kv put secret/lab/cloudflare api_token="$CLOUDFLARE_API_TOKEN"' >/dev/null
  echo "Seeded secret/lab/cloudflare"
else
  echo "No CLOUDFLARE_API_TOKEN: skipped secret/lab/cloudflare (the lab then uses the instance IP)"
fi
v kv put secret/lab/page message="Hello from Vault" >/dev/null
echo "Seeded secret/lab/page"
