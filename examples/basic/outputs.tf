# terraform output -raw tunnel_token
output "tunnel_token" {
  value     = module.tunnel.tunnel_token
  sensitive = true
}

# terraform output -json service_tokens
output "service_tokens" {
  value     = module.tunnel.service_tokens
  sensitive = true
}
