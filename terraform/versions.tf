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

  # Remote state in S3, in a versioned, private bucket.
  # make init passes the bucket name: -backend-config="bucket=$(TF_STATE_BUCKET)" (set in local.mk).
  # Each workspace gets its own key: terraform-ansible-demo/env/<workspace>/terraform-ansible-demo/terraform.tfstate.
  # A CI runner that stays in the default workspace can pick one key per deployment:
  #   terraform init -backend-config="bucket=..." -backend-config="key=terraform-ansible-demo/deployments/<deployment>.tfstate"
  backend "s3" {
    key                  = "terraform-ansible-demo/terraform.tfstate"
    workspace_key_prefix = "terraform-ansible-demo/env"
    region               = "eu-north-1"
    encrypt              = true
    use_lockfile         = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project     = "terraform-ansible-demo"
      environment = local.env
      managed_by  = "terraform"
    }
  }
}

# Vault is only contacted when var.use_vault is true (see data "vault_kv_secret_v2" in main.tf).
# The defaults point at the local dev server (vault/compose.yml); make passes them as TF_VAR_* values too.
provider "vault" {
  address          = var.vault_address
  token            = var.vault_token
  skip_child_token = true # use the token as is, no extra child token
}
