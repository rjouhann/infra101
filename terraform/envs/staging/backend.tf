# Remote state in S3, in a versioned, private bucket. This environment has its own state object:
# staging/terraform.tfstate (OpenTofu: tofu/staging/terraform.tfstate, set by make init).
# "s3" picks Terraform's built-in S3 client: with no endpoint set it talks to AWS (s3.<region>.amazonaws.com)
# and signs in like the AWS CLI (AWS_PROFILE, set in local.mk). A backend block cannot use variables, so
# make init passes the rest: -backend-config="bucket=$(TF_STATE_BUCKET)" -backend-config="region=$(AWS_REGION)".
# The region below is only the default. The bucket belongs to this project alone (make state-bucket).
# A CI runner passes the same -backend-config values (see .github/workflows/terraform.yml).
terraform {
  backend "s3" {
    key          = "staging/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true
  }

  # Other places for the same state (examples only: keep one backend block, then run make init again).
  #
  # Google Cloud Storage. Signs in with `gcloud auth application-default login` or a service account.
  # Locking is built in; turn on object versioning on the bucket.
  #   backend "gcs" {
  #     bucket = "infra101-tfstate"
  #     prefix = "staging"          # state at <prefix>/default.tfstate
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
