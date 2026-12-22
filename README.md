# Cloudflare tunnels with terraform
This repo uses Terraform to expose local apps running on docker as zero trust cloudflare tunnel applications. For my previous homelab setup, I did everything via the cloudflare web portal but that quickly gets tedious. 

There are three components to this:

1. **Terraform: tunnel, routes, DNS, and Access**
This repo is a Terraform module. Each module instance creates one tunnel (one per machine) and, for every entry in its `services` map, a DNS record, an ingress rule and optionally an Access app. Access groups and policies are defined by you, outside the module, and passed in by name, so several tunnels can share them.

Access apps allow every login method set up in your Zero Trust organization.

2. **Cloudflared container** (`examples/basic/compose.yml`). This is where the connection to the cloudflare tunnel terraform created actually happens.

3. **Shared docker network** that cloudflared and every app join, this lets the tunnel "see" the services it will expose.

## Layout

```text
main.tf, variables.tf, outputs.tf   root module: one tunnel + its services
modules/tunnel-service/             one service: DNS record, Access app, optional service token
examples/basic/                     a complete working config: access groups, one tunnel, compose.yml
```

## Usage

```hcl
module "tunnel" {
  source = "git::https://github.com/bobby060/homelab-cloudflare.git?ref=v0.1.0"

  account_id      = var.account_id
  zone_id         = var.zone_id
  domain          = "example.com"
  tunnel_name     = "home-lab"
  access_policies = { admins = cloudflare_zero_trust_access_policy.admins.id }

  services = {
    immich = {
      name      = "Immich"
      subdomain = "photos"                     # photos.example.com
      service   = "http://immich-server:2283"  # container on the tunnel network
      access    = ["admins"]                   # leave out to make it public
    }
  }
}
```

Each service takes:

| Field | Default | |
|---|---|---|
| `name` | required | display name of the Access app |
| `subdomain` | required | `<subdomain>.<domain>` |
| `service` | required | origin cloudflared connects to |
| `access` | `[]` | names from `access_policies`; empty = public |
| `session_duration` | `"24h"` | how long an Access login lasts |
| `type` | `"self_hosted"` | Access app type; `"ssh"` adds a browser terminal |
| `service_token` | `false` | also create a service token (see [App access with service tokens](#app-access-with-service-tokens)) |
| `service_token_header` | `null` | single header carrying the token as JSON |
| `service_token_duration` | `"8760h"` | token lifetime; `"forever"` never expires |

Outputs: `tunnel_id`, `tunnel_token` (for cloudflared) and `service_tokens`.

For several machines, call the module once per machine (or `for_each` over a map of machines) in one config that shares the access groups.

## Prerequisites

- A Zero Trust organization (team domain) with at least one login method enabled, e.g. One-time PIN
- No existing DNS records at the hostnames you're adding
- A Cloudflare API token with these permissions:
  - Account → Cloudflare Tunnel: Edit
  - Account → Access: Apps and Policies: Edit
  - Account → Access: Organizations, Identity Providers, and Groups: Edit
  - Zone → DNS: Edit (for your domain)

Export the token before running Terraform:

```bash
export CLOUDFLARE_API_TOKEN=<your api token>
```

## Setup steps

These use `examples/basic`. Copy it somewhere of your own (and switch its `source` to the git URL in the comment) if you want to keep your config in git.

1. Create the tunnel network

```bash
docker network create tunnel
```

2. Add each app to the tunnel network

In each app's compose file, declare the network and attach the service that cloudflared should reach:

```yaml
services:
  immich-server:
    # ...
    networks: [tunnel]

networks:
  tunnel:
    external: true
```

The service or container name (`immich-server` here) is the host you use in the `service` URL.

3. Configure Terraform

```bash
cd examples/basic
cp terraform.tfvars.example terraform.tfvars
```

Fill in your account ID, zone ID, domain, and the emails for each group.

4. Add each app to terraform

Add an entry to `services` in `main.tf` (there are examples there). Set `access` to policy names from `groups.tf`, or leave it out to make the service public. If native or mobile apps need to reach the service, also set `service_token = true` (see [App access with service tokens](#app-access-with-service-tokens)).

5. Apply terraform

`terraform init`, `terraform plan`, then `terraform apply`

6. Get the tunnel token from terraform

```bash
terraform output -raw tunnel_token
```

Put that in a .env file next to `compose.yml`

```text
TUNNEL_TOKEN=<your token>
```

7. Run `docker compose up -d` to deploy the tunnel.

Badabing, everything should work.

## SSH Service

You can use this system to expose your machine securely via SSH.

The `ssh` entry in the example exposes the host's SSH server at `ssh.<domain>`, behind the admins policy. cloudflared reaches the host through `host.docker.internal` (set in `compose.yml`). If ufw is on, allow the docker network to reach port 22:

```bash
sudo ufw allow from 172.18.0.0/16 to any port 22 proto tcp
```


### Client SSH Access Instructions
**From a terminal:** install `cloudflared` on your laptop and add to `~/.ssh/config`:

```text
Host ssh.<domain>.com
  ProxyCommand cloudflared access ssh --hostname %h
  User <server username>
  
```

Then `ssh ssh.<domain>.com`. The first connection opens a browser for the Access login.

**From a browser:** open `https://ssh.<domain>.com`, log in through Access, then enter your username and private key (or password if you don't do the SEC in DevSecOps)

## App access with service tokens

Native and mobile clients (e.g. the Karakeep or Immich apps) can't complete the Access browser login. If the client lets you set custom headers, give the service an Access service token instead:

```hcl
karakeep = {
  name          = "Karakeep"
  subdomain     = "karakeep"
  service       = "http://karakeep:3000"
  access        = ["admins"]   # browser logins still work
  service_token = true
}
```

This creates a service token and a `non_identity` (Service Auth) policy for that app. `access` is optional when `service_token` is set, so you can have an app that only accepts the token.

After `terraform apply`, get the credentials:

```bash
terraform output -json service_tokens
```

Then configure the client to send these headers on every request:

```text
CF-Access-Client-Id: <client_id>
CF-Access-Client-Secret: <client_secret>
```

The app's own auth is unaffected.

**Single-header clients:** if the client can only send one custom header, also set `service_token_header = "X-Access-Token"` (any name). The client then sends that header with a JSON value:

```text
X-Access-Token: {"cf-access-client-id":"<client_id>","cf-access-client-secret":"<client_secret>"}
```

**Notes:**
- Tokens expire after one year by default, after which the app will be blocked. Set `service_token_duration = "forever"` on the service for a non-expiring token.
- The client secret is stored in plain text in `terraform.tfstate`, so keep that file private.
- Anyone with the token gets through Access, so treat it like a password.


### AI Disclaimer
I used Claude Code for most of this, though the concept of "reusable Terraform module for Cloudflare connections" was mine. I've tried to go through it and tweak it to make it easy to understand and use, but hey, this is a personal project so can't spend too much time you know.
