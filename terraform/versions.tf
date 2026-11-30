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
  # The bucket belongs to this project alone (make state-bucket), so keys stay short.
  # Each workspace gets its own object: env/<workspace>/terraform.tfstate (OpenTofu: tofu-env/<workspace>/...).
  # A CI runner that stays in the default workspace can pick one key per deployment:
  # The bucket's Region is passed the same way (-backend-config="region=$(AWS_REGION)"); the value below is only the default.
  #   terraform init -backend-config="bucket=..." -backend-config="key=deployments/<deployment>.tfstate"
  backend "s3" {
    key                  = "terraform.tfstate"
    workspace_key_prefix = "env"
    region               = "eu-north-1"
    encrypt              = true
    use_lockfile         = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project     = "infra101"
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
