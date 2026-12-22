output "tunnel_id" {
  value = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

# Goes in TUNNEL_TOKEN for the cloudflared container
output "tunnel_token" {
  value     = data.cloudflare_zero_trust_tunnel_cloudflared_token.this.token
  sensitive = true
}

output "service_tokens" {
  value     = { for k, m in module.service : k => m.service_token if m.service_token != null }
  sensitive = true
}
