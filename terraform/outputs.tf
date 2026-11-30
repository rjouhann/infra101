output "environment" {
  value = local.env
}

output "tool" {
  value = local.tool
}

output "public_ip" {
  description = "The first server (kept for the tools that handle one instance)."
  value       = aws_instance.web[0].public_ip
}

output "public_ips" {
  description = "Every server, in order."
  value       = aws_instance.web[*].public_ip
}

output "url" {
  description = "The DNS name, or the public IP when DNS is off (no Cloudflare token)."
  value       = var.dns_enabled ? "http://${local.fqdn}" : "http://${aws_instance.web[0].public_ip}"
}

output "url_by_ip" {
  value = "http://${aws_instance.web[0].public_ip}"
}

output "allowed_cidrs" {
  value = local.allowed_cidrs
}

output "deployment" {
  value = local.deployment
}

output "instance_id" {
  value = aws_instance.web[0].id
}

output "instance_ids" {
  value = aws_instance.web[*].id
}

output "security_group_id" {
  value = aws_security_group.web.id
}

output "fqdn" {
  value = local.fqdn
}

output "inventory" {
  description = "Ansible inventory without the key file (a CI runner adds its own)."
  value       = local.inventory
}

output "ssh" {
  value = "ssh -i ${abspath("${path.module}/keys/${local.deployment}.pem")} ec2-user@${aws_instance.web[0].public_ip}"
}

output "ansible" {
  value = "cd ../ansible && ansible-playbook -i inventory/${local.deployment}.ini site.yml"
}

output "vault_message" {
  description = "Message read from Vault (empty when use_vault is false)."
  value       = local.vault_message
}
