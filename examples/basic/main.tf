# One tunnel for one machine. For several machines, add more module blocks (or use
# for_each over a map of machines); they can all share the access policies in groups.tf.
module "tunnel" {
  # Outside this repo, use:
  #   source = "git::https://github.com/bobby060/homelab-cloudflare.git?ref=v0.1.0"
  source = "../.."

  account_id      = var.account_id
  zone_id         = var.zone_id
  domain          = var.domain
  tunnel_name     = "home-lab"
  access_policies = local.access_policies

  services = {
    # How to add this host via ssh
    ssh = {
      name      = "SSH"
      subdomain = "ssh"
      service   = "ssh://host.docker.internal:22"
      access    = ["admins"]
      type      = "ssh"
    }
    # A service with no access policies, so it's public
    anylist-mcp = {
      name      = "Anylist MCP"
      subdomain = "anylist-mcp"
      service   = "http://anylist-mcp:3000"
    }
    # Browser login for admins, plus a service token for the mobile app
    karakeep = {
      name          = "Karakeep"
      subdomain     = "karakeep"
      service       = "http://karakeep:3000"
      access        = ["admins"]
      service_token = true
    }
    uptime-kuma = {
      name      = "Uptime Kuma"
      subdomain = "up"
      service   = "http://uptime-kuma:3001"
      access    = ["admins"]
    }
    # immich = {
    #   name             = "Immich"
    #   subdomain        = "photos"
    #   service          = "http://immich-server:2283"
    #   access           = ["family"]
    #   session_duration = "720h"
    #   service_token    = true
    # }
  }
}
