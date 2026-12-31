variable "account_id" {
  type        = string
  description = "Cloudflare account containing the zone and the Zero Trust team."
}

variable "team_name" {
  type        = string
  description = "Access team slug, without the cloudflareaccess.com suffix."
}

variable "google_idp_id" {
  type        = string
  description = "Existing Workspace identity provider with mandatory MFA."
}

variable "staff_groups" {
  type        = object({ support = string, marketing = string })
  description = "Existing Access group IDs restricted to the matching Workspace groups."
  validation {
    condition     = var.staff_groups.support != var.staff_groups.marketing
    error_message = "Use separate staff groups."
  }
}

variable "private_origins" {
  type        = object({ api = string, admin = string, blog = string })
  description = "Three distinct private DNS names. Each origin serves a trusted certificate for its public host."
  validation {
    condition = length(distinct(values(var.private_origins))) == 3 && alltrue([
      for host in values(var.private_origins) : can(regex("^[a-z0-9-]+([.][a-z0-9-]+)+$", host))
    ])
    error_message = "Supply three distinct internal hostnames without ports or schemes."
  }
}

variable "connector_secrets" {
  type        = object({ api = string, admin = string, blog = string })
  description = "Inject independent random connector secrets via the protected runner. Restrict state as secret material."
  sensitive   = true
  validation {
    condition = length(distinct(values(var.connector_secrets))) == 3 && alltrue([
      for value in values(var.connector_secrets) : can(regex("^[A-Za-z0-9+/]{43}=$", value))
    ])
    error_message = "Use a separate base64-encoded 32-byte secret for each tunnel."
  }
}

variable "dns_routes" {
  description = "One imported proxied record per host. Confirm address conversions only after DNS readback."
  type = map(object({
    previous_type     = string
    previous_target   = string
    use_tunnel        = bool
    address_on_tunnel = optional(bool, false)
  }))
  default = {}
  validation {
    condition = alltrue([for key, route in var.dns_routes :
      contains(["api", "admin", "blog"], key) && contains(["A", "AAAA", "CNAME"], route.previous_type) &&
      length(trimspace(route.previous_target)) > 0 && (
        route.previous_type == "CNAME" ? !route.address_on_tunnel :
        route.previous_type == "A" ? can(cidrnetmask("${route.previous_target}/32")) :
        can(cidrhost("${route.previous_target}/128", 0))
      )
    ])
    error_message = "Specify a verified previous address or CNAME for each route."
  }
}

locals {
  hosts = { api = "api.learnapp.example", admin = "admin.learnapp.example", blog = "www.learnapp.example" }
  protected_paths = {
    admin  = { domain = local.hosts.admin, group = "support" }
    login  = { domain = "${local.hosts.blog}/blog/wp-login.php", group = "marketing" }
    editor = { domain = "${local.hosts.blog}/blog/wp-admin", group = "marketing" }
  }
}

resource "cloudflare_zero_trust_access_policy" "staff" {
  for_each   = var.staff_groups
  account_id = var.account_id
  name       = "Learnapp ${each.key} only"
  decision   = "allow"
  include {
    group = [each.value]
  }
}

resource "cloudflare_zero_trust_access_application" "staff" {
  for_each         = local.protected_paths
  account_id       = var.account_id
  name             = "Learnapp ${each.key}"
  type             = "self_hosted"
  domain           = each.value.domain
  session_duration = "1h"
  allowed_idps     = [var.google_idp_id]
  policies         = [cloudflare_zero_trust_access_policy.staff[each.value.group].id]
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "origin" {
  for_each   = local.hosts
  account_id = var.account_id
  name       = "learnapp-${each.key}"
  config_src = "cloudflare"
  secret     = var.connector_secrets[each.key]
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "origin" {
  for_each   = local.hosts
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.origin[each.key].id
  config {
    ingress_rule {
      hostname = each.value
      path     = each.key == "blog" ? "^/blog(/.*)?$" : null
      service  = "https://${var.private_origins[each.key]}:443"
      origin_request {
        origin_server_name = each.value
        http_host_header   = each.value
        no_tls_verify      = false
        dynamic "access" {
          for_each = each.key == "admin" ? [1] : []
          content {
            required  = true
            team_name = var.team_name
            aud_tag   = [cloudflare_zero_trust_access_application.staff["admin"].aud]
          }
        }
      }
    }
    ingress_rule {
      service = "http_status:404"
    }
  }
}

# v4.52 replaces records on type changes. For addresses, follow the verified
# live type. Request a same-ID edit separately, with reconciliation paused.
locals {
  route_active = {
    for k, r in var.dns_routes : k => r.previous_type == "CNAME" ? r.use_tunnel : r.address_on_tunnel
  }
}

resource "cloudflare_record" "route" {
  for_each = var.dns_routes
  zone_id  = var.zone_id
  name     = local.hosts[each.key]
  type     = local.route_active[each.key] ? "CNAME" : each.value.previous_type
  content  = local.route_active[each.key] ? cloudflare_zero_trust_tunnel_cloudflared.origin[each.key].cname : each.value.previous_target
  proxied  = true
  ttl      = 1

  depends_on = [cloudflare_zero_trust_tunnel_cloudflared_config.origin, cloudflare_zero_trust_access_application.staff]
  lifecycle {
    prevent_destroy = true
  }
}

# Reviewable instructions only. No provider call or secret in this output.
output "pending_address_edits" {
  description = "Review each change against live DNS. Preserve the record ID and all unrelated settings."
  value = {
    for k, r in var.dns_routes : k => {
      record_id = cloudflare_record.route[k].id
      name      = local.hosts[k]
      type      = r.use_tunnel ? "CNAME" : r.previous_type
      content   = r.use_tunnel ? cloudflare_zero_trust_tunnel_cloudflared.origin[k].cname : r.previous_target
      proxied   = true
      ttl       = 1
    } if r.previous_type != "CNAME" && r.use_tunnel != r.address_on_tunnel
  }
}
