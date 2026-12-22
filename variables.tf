variable "account_id" {
  type        = string
  description = "cloudflare account id"
}

variable "zone_id" {
  type        = string
  description = "cloudflare dns zone id for your domain"
}

variable "domain" {
  type        = string
  description = "base domain that service subdomains are created under, e.g. example.com"
}

variable "tunnel_name" {
  type        = string
  description = "name of the tunnel in Cloudflare, e.g. the machine it runs on"
}

variable "access_policies" {
  type        = map(string)
  description = "Access policy ids by name; services refer to these names in `access`"
  default     = {}
}

variable "services" {
  description = <<-EOT
    Services to expose through the tunnel, keyed by an id. Each one gets a DNS record,
    an ingress rule and, if `access` or `service_token` is set, an Access app.

      name                   -> display name of the Access app
      subdomain              -> <subdomain>.<domain>
      service                -> origin cloudflared connects to, e.g. http://immich-server:2283
      access                 -> names from var.access_policies; empty = public
      session_duration       -> how long an Access login lasts
      type                   -> Access app type; "ssh" adds a browser terminal
      service_token          -> also create a service token so apps can auth with headers
      service_token_header   -> optional single header carrying the token as JSON
      service_token_duration -> token lifetime, e.g. "8760h" or "forever"
  EOT
  type = map(object({
    name                   = string
    subdomain              = string
    service                = string
    access                 = optional(list(string), [])
    session_duration       = optional(string, "24h")
    type                   = optional(string, "self_hosted")
    service_token          = optional(bool, false)
    service_token_header   = optional(string)
    service_token_duration = optional(string, "8760h")
  }))
}
