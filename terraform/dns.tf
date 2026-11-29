# --- DNS: <env>.demo.rjouhann.net -> the instance, in Cloudflare -------------------------------------
# DNS only (not proxied): a proxied record would send traffic from Cloudflare's IPs, which the
# security group refuses, since only your IP may connect.
# The provider reads CLOUDFLARE_API_TOKEN (the Makefile takes it from the Bitwarden item "Cloudflare").
# The token needs Zone:Read and DNS:Edit on the zone.

provider "cloudflare" {}

data "cloudflare_zone" "this" {
  filter = {
    name = var.domain
  }
}

resource "cloudflare_dns_record" "web" {
  zone_id = data.cloudflare_zone.this.zone_id
  name    = local.fqdn
  type    = "A"
  content = aws_instance.web.public_ip
  ttl     = 60
  proxied = false
  comment = "terraform-ansible-demo (${local.env}), managed by Terraform"
}
