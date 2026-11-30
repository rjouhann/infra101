variable "region" {
  description = "The project's selected Region. Every Regional resource must live here. make passes AWS_REGION."
  type        = string
  default     = "eu-north-1"
}

variable "dns_enabled" {
  description = "Create the Cloudflare DNS record. make sets it to false when CLOUDFLARE_API_TOKEN is empty: the lab then uses the instance's IP."
  type        = bool
  default     = true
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

variable "use_vault" {
  description = "Read secret/lab/page from Vault (make plan SECRETS=vault). false = no Vault needed."
  type        = bool
  default     = false
}

variable "vault_address" {
  description = "Vault address. The default is the local dev server."
  type        = string
  default     = "http://127.0.0.1:8200"
}

variable "vault_token" {
  description = "Vault token. The default is the dev server's fixed token, not a real secret."
  type        = string
  default     = "dev-only-token"
  sensitive   = true
}

variable "instance_count" {
  description = "How many web servers. More than 1 needs config_tool = ansible. Max 3 to keep the lab cheap."
  type        = number
  default     = 1

  validation {
    condition     = var.instance_count >= 1 && var.instance_count <= 3
    error_message = "instance_count must be 1, 2 or 3."
  }
}

variable "config_tool" {
  description = "Which tool configures the instance. One tool per instance: changing it replaces the instance."
  type        = string
  default     = "ansible"

  validation {
    condition     = contains(["ansible", "puppet", "chef", "helm", "argocd", "packer"], var.config_tool)
    error_message = "config_tool must be one of: ansible, puppet, chef, helm, argocd, packer."
  }
}

# Per-environment settings, picked by var.environment or else the current workspace
# (`terraform workspace select staging|prod`).
locals {
  environments = {
    staging = {
      accent = "#F2A93B" # banner colour on the page
    }
    prod = {
      accent = "#2CCB8F"
    }
  }

  # Per-tool sizing. t3.micro is the Free Tier type in most Regions; k3s (helm, argocd) needs more memory.
  tools = {
    ansible = { instance_type = "t3.micro", volume_size = 8, kubernetes = false }
    puppet  = { instance_type = "t3.micro", volume_size = 8, kubernetes = false }
    chef    = { instance_type = "t3.micro", volume_size = 8, kubernetes = false }
    packer  = { instance_type = "t3.micro", volume_size = 8, kubernetes = false }
    helm    = { instance_type = "t3.small", volume_size = 20, kubernetes = true }
    argocd  = { instance_type = "t3.small", volume_size = 20, kubernetes = true }
  }

  tool       = var.config_tool
  tool_cfg   = local.tools[local.tool]
  env        = var.environment != "" ? var.environment : terraform.workspace
  known      = contains(keys(local.environments), local.env)
  settings   = merge(local.known ? local.environments[local.env] : local.environments.staging, local.tool_cfg) # plan is refused below anyway
  deployment = var.deployment != "" ? var.deployment : local.env
  name       = "tf-ansible-${local.deployment}"
  fqdn       = var.dns_enabled ? "${local.deployment}.demo.${var.domain}" : "" # empty = no DNS name
}
