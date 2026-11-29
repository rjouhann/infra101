# --- DNS: <env>.demo.rjouhann.net -> the instance, in Cloudflare -------------------------------------
# DNS only (not proxied): a proxied record would send traffic from Cloudflare's IPs, which the
# security group refuses, since only your IP may connect.
# The provider reads CLOUDFLARE_API_TOKEN (the Makefile takes it from local.mk).
# The token needs Zone:Read and DNS:Edit on the zone.

provider "cloudflare" {}

data "cloudflare_zone" "this" {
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
  count   = var.instance_count
  zone_id = data.cloudflare_zone.this.zone_id
  name    = local.fqdn
  type    = "A"
  content = aws_instance.web[count.index].public_ip
  ttl     = 60
  proxied = false
  comment = "terraform-ansible-demo (${local.env}), managed by Terraform"
}
