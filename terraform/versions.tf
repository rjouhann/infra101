terraform {
  required_version = ">= 1.10"

  required_providers {
    aws        = { source = "hashicorp/aws", version = "~> 5.0" }
    http       = { source = "hashicorp/http", version = "~> 3.4" }
    tls        = { source = "hashicorp/tls", version = "~> 4.0" }
    local      = { source = "hashicorp/local", version = "~> 2.5" }
    cloudflare = { source = "cloudflare/cloudflare", version = "~> 5.0" }
  }

  # Remote state in S3, in the bucket kestra-demo-lab-tfstate-<account id> (versioned, private).
  # The Makefile passes the bucket name at init: -backend-config="bucket=...".
  # Each workspace gets its own key: terraform-ansible-demo/env/<workspace>/terraform-ansible-demo/terraform.tfstate.
  # Kestra stays in the default workspace and picks one key per deployment:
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
