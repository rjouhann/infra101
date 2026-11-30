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
  # "s3" picks Terraform's built-in S3 client: with no endpoint set it talks to AWS (s3.<region>.amazonaws.com)
  # and signs in like the AWS CLI (AWS_PROFILE, set in local.mk). A backend block cannot use variables, so
  # make init passes the rest: -backend-config="bucket=$(TF_STATE_BUCKET)" -backend-config="region=$(AWS_REGION)".
  # The region below is only the default.
  # The bucket belongs to this project alone (make state-bucket), so keys stay short.
  # Each workspace gets its own object: env/<workspace>/terraform.tfstate (OpenTofu: tofu-env/<workspace>/...).
  # A CI runner that stays in the default workspace can pick one key per deployment:
  #   terraform init -backend-config="bucket=..." -backend-config="key=deployments/<deployment>.tfstate"
  backend "s3" {
    key                  = "terraform.tfstate"
    workspace_key_prefix = "env"
    region               = "eu-north-1"
    encrypt              = true
    use_lockfile         = true
  }

  # Other places for the same state (examples only: keep one backend block, then run make init again).
  #
  # Google Cloud Storage. Signs in with `gcloud auth application-default login` or a service account.
  # Locking is built in; turn on object versioning on the bucket.
  #   backend "gcs" {
  #     bucket = "infra101-tfstate"
  #     prefix = "env"              # state at env/<workspace>.tfstate
  #   }
  #
  # Azure Blob Storage. Signs in with `az login`, a service principal or a managed identity.
  # Locking uses a lease on the blob; turn on blob versioning or soft delete.
  #   backend "azurerm" {
  #     resource_group_name  = "infra101"
  #     storage_account_name = "infra101tfstate"   # globally unique, lowercase, no dashes
  #     container_name       = "tfstate"
  #     key                  = "terraform.tfstate"
  #     use_azuread_auth     = true                # Entra ID instead of the account key
  #   }
  #
  # MinIO or any S3-compatible store (Ceph, Cloudflare R2, Wasabi): same "s3" backend, your own endpoint,
  # and the AWS-only checks turned off. Keys go in AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY or a profile.
  #   backend "s3" {
  #     bucket                      = "infra101-tfstate"
  #     key                         = "terraform.tfstate"
  #     region                      = "us-east-1"   # any value, MinIO ignores it
  #     endpoints                   = { s3 = "https://minio.example.internal:9000" }
  #     use_path_style              = true          # host/bucket instead of bucket.host
  #     skip_credentials_validation = true          # no AWS STS
  #     skip_requesting_account_id  = true
  #     skip_metadata_api_check     = true          # no EC2 metadata server
  #     skip_region_validation      = true
  #     skip_s3_checksum            = true          # some S3 clones reject the newer checksums
  #     use_lockfile                = true          # needs conditional writes (recent MinIO has them)
  #   }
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
