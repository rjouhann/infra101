#!/usr/bin/env bash
# Writes the lab's secrets into the dev Vault (KV v2 mounted at secret/).
# CLOUDFLARE_API_TOKEN must already be in the environment (make exports it from local.mk).
# It is passed to the container by name, so its value never appears on a command line or in the output.
set -euo pipefail
: "${CLOUDFLARE_API_TOKEN:?CLOUDFLARE_API_TOKEN is not set (see local.mk.example)}"

v() { docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token -e CLOUDFLARE_API_TOKEN lab-vault vault "$@"; }

# api_token=- reads the value from stdin; here we pass it through the container's environment instead.
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token -e CLOUDFLARE_API_TOKEN lab-vault \
  sh -c 'vault kv put secret/lab/cloudflare api_token="$CLOUDFLARE_API_TOKEN"' >/dev/null
v kv put secret/lab/page message="Hello from Vault" >/dev/null
echo "Seeded secret/lab/cloudflare and secret/lab/page"
