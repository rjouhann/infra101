# Vault: keeping secrets out of files

## Why not files, state or Git
A token in a file gets copied, pasted in chat, committed by accident. A value in Terraform state is readable by anyone who can read the state bucket. Git keeps it forever. Secrets belong in one place built for them, and tools should fetch them when needed.

## Basics
- **KV engine**: a versioned key/value store. Here: `secret/lab/cloudflare` (field `api_token`) and `secret/lab/page` (field `message`).
- **Tokens**: you prove who you are with a token. Each has a lifetime and carries **policies**.
- **Policies**: rules like "this token may read `secret/lab/*` and nothing else". Least privilege lives here.
- **Dev vs real server**: the lab runs `vault server -dev`: in memory, already unsealed, plain HTTP, fixed root token (`dev-only-token`). Stop it and everything is gone. A real server uses disk and TLS, must be unsealed, and never hands out a root token for daily use.

## Static vs dynamic secrets
- **Static** (here): you store a value, Vault returns it. Someone still has to rotate it.
- **Dynamic**: Vault creates a credential on demand and deletes it after a short time. For example, the AWS secrets engine returns an access key valid for 15 minutes. Nothing long-lived can leak. Not built here.

## Terraform caveat
A value read through a provider (the `vault_kv_secret_v2` data source) is written to the Terraform state, even if marked sensitive. Fine for a greeting. For real secrets, protect the state or deliver them another way.

## Run it
```
make vault-up                       # start Vault in OrbStack, write the two secrets
make plan ENV=prod SECRETS=vault    # token comes from Vault; output vault_message = "Hello from Vault"
make plan ENV=prod                  # default: token from local.mk, no Vault needed
make vault-down                     # stop and forget everything
```
Look inside (the `vault` CLI runs in the container):
```
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token lab-vault vault kv get secret/lab/page
```
With a local `vault` CLI: `export VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN=dev-only-token; vault kv get secret/lab/page`.
For the web UI, open http://127.0.0.1:8200 and sign in with the token.

Walkthrough: [learn/08-drift-ci-secrets.md](../learn/08-drift-ci-secrets.md).
