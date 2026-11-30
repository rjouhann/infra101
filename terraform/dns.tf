# --- DNS (optional): <env>.demo.rjouhann.net -> the instance, in Cloudflare ---------------------------
# Only when var.dns_enabled is true (make sets it when CLOUDFLARE_API_TOKEN is not empty). Without it there is no
# record and the lab is reached by the instance's public IP.
# DNS only (not proxied): a proxied record would send traffic from Cloudflare's IPs, which the
# security group refuses, since only your IP may connect.
# The provider reads CLOUDFLARE_API_TOKEN (the Makefile takes it from local.mk).
# The token needs Zone:Read and DNS:Edit on the zone.

# With DNS off there is no token and no record. The placeholder only stops the provider from complaining about a
# missing or malformed credential; with count = 0 it never calls Cloudflare. With DNS on, null means "read CLOUDFLARE_API_TOKEN".
provider "cloudflare" {
  api_token = var.dns_enabled ? null : "dns_disabled_placeholder_token_000000000" # must look like a 40-char token
}

data "cloudflare_zone" "this" {
  count = var.dns_enabled ? 1 : 0
  filter = {
    name = var.domain
  }
}

# One A record per server, all with the same name: this is "round-robin DNS". A resolver gets every IP and a
# browser picks one, so refreshing the page may land on another server. With one server it is a single record.
moved {
  from = cloudflare_dns_record.web
  to   = cloudflare_dns_record.web[0]
}

resource "cloudflare_dns_record" "web" {
  count   = var.dns_enabled ? var.instance_count : 0
  zone_id = data.cloudflare_zone.this[0].zone_id
  name    = local.fqdn
  type    = "A"
  content = aws_instance.web[count.index].public_ip
  ttl     = 60
  proxied = false
  comment = "infra101 (${local.env}), managed by Terraform"
}
