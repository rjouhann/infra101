# The module only says which providers it needs. Each environment (envs/<env>/providers.tf) configures them
# and picks the versions, and holds the backend.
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
