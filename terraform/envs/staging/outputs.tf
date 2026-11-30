output "environment" {
  value = module.web.environment
}

output "tool" {
  value = module.web.tool
}

output "public_ip" {
  description = "The first server (kept for the tools that handle one instance)."
  value       = module.web.public_ip
}

output "public_ips" {
  description = "Every server, in order."
  value       = module.web.public_ips
}

output "url" {
  description = "The DNS name, or the public IP when DNS is off (no Cloudflare token)."
  value       = module.web.url
}

output "url_by_ip" {
  value = module.web.url_by_ip
}

output "allowed_cidrs" {
  value = module.web.allowed_cidrs
}

output "deployment" {
  value = module.web.deployment
}

output "instance_id" {
  value = module.web.instance_id
}

output "instance_ids" {
  value = module.web.instance_ids
}

output "security_group_id" {
  value = module.web.security_group_id
}

output "fqdn" {
  value = module.web.fqdn
}

output "inventory" {
  description = "Ansible inventory without the key file (a CI runner adds its own)."
  value       = module.web.inventory
}

output "ssh" {
  value = module.web.ssh
}

output "ansible" {
  value = module.web.ansible
}

output "vault_message" {
  description = "Message read from Vault (empty when use_vault is false)."
  value       = module.web.vault_message
}
