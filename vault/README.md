# Vault: keeping secrets out of files

## Why not files, state or Git
A token in a file gets copied, pasted in a chat, committed by accident. A value in Terraform state is readable by anyone who can read the state bucket. Git keeps it forever. So secrets should live in one place built for it, and tools should fetch them at the moment they need them.

## Vault basics
- **KV engine**: a key/value store with versions. Here: `secret/lab/cloudflare` (field `api_token`) and `secret/lab/page` (field `message`).
- **Tokens**: you prove who you are with a token. Each token has a lifetime and carries **policies**.
- **Policies**: rules like "this token may read `secret/lab/*` and nothing else". Least privilege lives here.
- **Dev vs real server**: this lab runs `vault server -dev`: in memory, already unsealed, plain HTTP, a fixed root token (`dev-only-token`). Stop it and everything is gone. A real server stores data on disk, must be unsealed, uses TLS, and never hands out a root token for daily use.

## Static vs dynamic secrets
- **Static** (what we do here): you store a value, Vault returns it. Someone still has to rotate it.
- **Dynamic**: Vault creates a credential on demand and deletes it after a short time. Example: the AWS secrets engine calls AWS and returns an access key valid for, say, 15 minutes. Nothing long-lived to leak. Not built here, only explained.

## Terraform caveat
A value read through a provider (the `vault_kv_secret_v2` data source) is written to the Terraform state, even if marked sensitive. Fine for a greeting; for real secrets, protect the state or pass them to the app by another route.

## Run it
```
make vault-up                       # start Vault in Docker, write the two secrets
make plan ENV=prod SECRETS=vault    # token comes from Vault; output vault_message = "Hello from Vault"
make plan ENV=prod                  # default: token from local.mk, no Vault needed
make vault-down                     # stop and forget everything
```
Look inside (the `vault` CLI runs in the container):
```
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token lab-vault vault kv get secret/lab/page
```
With a local `vault` CLI: `export VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN=dev-only-token; vault kv get secret/lab/page`.
Open http://127.0.0.1:8200 in a browser and sign in with the token for the web UI.
