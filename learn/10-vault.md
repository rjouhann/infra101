# 10. Vault: fetch secrets when needed, keep them out of files

> **You will learn:** why secrets should not live in files, and how a tool reads one from Vault at run time.
> **Time:** about 10 minutes · **Cost:** free, plan only (Docker runs locally) · **Creates in AWS:** nothing

## Before you start
- `brew install --cask docker` and Docker Desktop running.
- Your Cloudflare token set in `local.mk` ([00 Start here](00-start-here.md)). The seed script copies it into Vault.
- Reference: [vault/README.md](../vault/README.md).

## Steps
1. **Start Vault.** It runs in Docker in dev mode, and the script writes the lab's secrets into it.
   ```bash
   make vault-up
   ```
   **You should see:** a container `lab-vault` starting, then `Seeded secret/lab/cloudflare and secret/lab/page`.
2. **Read a secret back.** The page message is not sensitive, so printing it is fine.
   ```bash
   docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=dev-only-token lab-vault \
     vault kv get -field=message secret/lab/page
   ```
   **You should see:** `Hello from Vault`.
3. **Open the web UI.** Go to http://127.0.0.1:8200 and sign in with the token `dev-only-token`.
   **You should see:** the `secret/` engine, then `lab`, with two entries: `cloudflare` and `page`.
4. **Plan with the token from Vault.** The Makefile reads the Cloudflare token from Vault instead of `local.mk`.
   ```bash
   make plan ENV=prod SECRETS=vault
   ```
   **You should see:** a normal plan, with `vault_message = "Hello from Vault"` among the outputs.
5. **Plan the usual way.** The token comes from `local.mk`, with no Vault.
   ```bash
   make plan ENV=prod
   ```
   **You should see:** the same plan, without the `vault_message` text.

## Break it on purpose
1. Stop Vault, then plan with it.
   ```bash
   make vault-down
   make plan ENV=prod SECRETS=vault
   ```
   **You should see:** an error: no token to read, so the Cloudflare provider cannot authenticate. Dev mode keeps everything in memory, so stopping Vault forgets every secret.
2. Start it again:
   ```bash
   make vault-up
   ```
   **You should see:** `Seeded secret/lab/cloudflare and secret/lab/page`.

## What just happened
- A secret in a file gets copied, pasted in chat or committed. A secret in Terraform state can be read by anyone who can read the state bucket. Vault is one place built for secrets.
- The Makefile asked Vault for the token **when needed**. Nothing was written to a file.
- A **token** proves who you are. **Policies** say what it may read. The dev token is root: never do that for real.
- Dev mode is in memory, unsealed, plain HTTP, with a fixed token. It is a learning tool only.
- Caveat: a value Terraform reads from Vault is written to its state. Fine for a greeting, not for a password.

## In real life
- A real Vault runs highly available, on disk, with TLS, and is unsealed by a process. Nobody uses a root token day to day.
- **Dynamic secrets** are the big win: Vault creates a database or cloud credential on request, valid for minutes, then deletes it. Nothing long-lived can leak.
- Pipelines log in to Vault with their own identity (OIDC, step 08) and read only their own paths.
- Rotation is routine: change the secret in one place and every consumer picks it up. Step 14 rotates an SSH key.
- Words to know: **KV engine**, **token**, **policy**, **seal**, **dynamic secret**, **lease**.

## Clean up
```bash
make vault-down
```
**You should see:** the container `lab-vault` stopped and removed.

## Check yourself
1. Why not keep the token in a file?
2. What is a dynamic secret?
3. What happens to the secrets when you stop the dev Vault?

<details><summary>Answers</summary>

1. Files get copied, pasted and committed. Vault is one controlled place, read when needed.
2. A credential Vault creates on demand and deletes after a short time.
3. They are gone: dev mode keeps everything in memory.
</details>

Next: [11 OpenTofu](11-opentofu.md).
