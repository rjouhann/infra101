variable "region" {
  description = "The project's selected Region. Every Regional resource must live here."
  type        = string
  default     = "eu-north-1"
}

variable "domain" {
  description = "Cloudflare zone. Each environment gets <env>.demo.<domain>."
  type        = string
  default     = "rjouhann.net"
}

variable "environment" {
  description = "staging or prod. Empty = the current workspace (local use). A CI runner that stays in the default workspace sets it."
  type        = string
  default     = ""
}

variable "deployment" {
  description = "Names the resources (tf-ansible-<deployment>) and the DNS record (<deployment>.demo.<domain>). Empty = the environment."
  type        = string
  default     = ""
}

variable "ssh_public_key" {
  description = "Public key installed on the instance. Empty = Terraform generates a key pair (local use)."
  type        = string
  default     = ""
}

variable "write_local_files" {
  description = "Write keys/<deployment>.pem and ../ansible/inventory/<deployment>.ini for make. A CI runner sets false."
  type        = bool
  default     = true
}

variable "allowed_cidrs" {
  description = "CIDRs allowed to SSH to the instance (HTTP is open to everyone). Empty = your current public IP only, detected at plan time."
  type        = list(string)
  default     = []
}

# Per-environment settings, picked by var.environment or else the current workspace
# (`terraform workspace select staging|prod`).
# t3.micro is the Free Tier instance type in eu-north-1.
locals {
  environments = {
    staging = {
      instance_type = "t3.micro"
      volume_size   = 8
      accent        = "#F2A93B" # banner colour on the demo page
    }
    prod = {
      instance_type = "t3.micro"
      volume_size   = 8
      accent        = "#2CCB8F"
    }
  }

  env        = var.environment != "" ? var.environment : terraform.workspace
  known      = contains(keys(local.environments), local.env)
  settings   = local.known ? local.environments[local.env] : local.environments.staging # plan is refused below anyway
  deployment = var.deployment != "" ? var.deployment : local.env
  name       = "tf-ansible-${local.deployment}"
  fqdn       = "${local.deployment}.demo.${var.domain}"
}
