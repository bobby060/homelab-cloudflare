# One Cloudflare tunnel plus everything routed through it: a DNS record, an ingress
# rule and (optionally) an Access app for each entry in var.services.

resource "random_bytes" "tunnel_secret" {
  length = 32
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "this" {
  account_id    = var.account_id
  name          = var.tunnel_name
  config_src    = "cloudflare" # remotely managed
  tunnel_secret = random_bytes.tunnel_secret.base64
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "this" {
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

module "service" {
  source   = "./modules/tunnel-service"
  for_each = var.services

  account_id        = var.account_id
  zone_id           = var.zone_id
  tunnel_id         = cloudflare_zero_trust_tunnel_cloudflared.this.id
  name              = each.value.name
  hostname          = "${each.value.subdomain}.${var.domain}"
  service           = each.value.service
  access_policy_ids = [for p in each.value.access : var.access_policies[p]]
  session_duration  = each.value.session_duration
  app_type          = each.value.type

  service_token          = each.value.service_token
  service_token_header   = each.value.service_token_header
  service_token_duration = each.value.service_token_duration
}

# Assemble ingress (catch-all must be last)
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "this" {
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id

  config = {
    ingress = concat(
      [for m in module.service : { hostname = m.hostname, service = m.service }],
      [{ service = "http_status:404" }],
    )
  }
}
