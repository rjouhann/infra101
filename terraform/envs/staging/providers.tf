terraform {
  required_version = ">= 1.10"

  required_providers {
    aws        = { source = "hashicorp/aws", version = "~> 5.0" }
    http       = { source = "hashicorp/http", version = "~> 3.4" }
    tls        = { source = "hashicorp/tls", version = "~> 4.0" }
    local      = { source = "hashicorp/local", version = "~> 2.5" }
    cloudflare = { source = "cloudflare/cloudflare", version = "~> 5.0" }
    vault      = { source = "hashicorp/vault", version = "~> 4.8" }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project     = "infra101"
      environment = "staging"
      managed_by  = "terraform"
    }
  }
}

# Cloudflare is optional. The module creates a record only when var.dns_enabled is true.
# With DNS off there is no token and no record. The placeholder only stops the provider from complaining about a
# missing or malformed credential; with count = 0 it never calls Cloudflare. With DNS on, null means "read CLOUDFLARE_API_TOKEN".
provider "cloudflare" {
  api_token = var.dns_enabled ? null : "dns_disabled_placeholder_token_000000000" # must look like a 40-char token
}


# Vault is only contacted when var.use_vault is true (see data "vault_kv_secret_v2" in the module).
# The defaults point at the local dev server (vault/compose.yml); make passes them as TF_VAR_* values too.
provider "vault" {
  address          = var.vault_address
  token            = var.vault_token
  skip_child_token = true # use the token as is, no extra child token
}
