terraform {
  required_version = ">= 1.5.0"
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.52.0"
    }
  }
}

variable "zone_id" {
  type        = string
  description = "Cloudflare zone id of learnapp.example"
  default     = "0123456789abcdef0123456789abcdef"
}

variable "edge_controls" {
  description = "Enable independently after client checks. The first stage protects uploads and preserves the existing login limits."
  type        = set(string)
  default     = ["uploads"]
  validation {
    condition = length(setsubtract(var.edge_controls, [
      "search", "uploads", "xmlrpc", "wp_post", "auth_tuned", "voucher_rate"
    ])) == 0
    error_message = "Unknown rollout control. See ROLLOUT.md."
  }
}

variable "pause_auth_rate" {
  description = "Emergency rollback for a verified rate-rule regression. Restore coverage after review."
  type        = bool
  default     = false
}

variable "temporary_abuse_blocks" {
  description = "Review every 72 hours. Retire after the account controls pass verification."
  type        = bool
  default     = true
}

variable "retirement_checks" {
  description = "Set only after Security reviews the linked staging and production change evidence."
  type = object({
    login_step_up = bool
    voucher_limit = bool
    client_tests  = bool
    review_id     = string
  })
  default = { login_step_up = false, voucher_limit = false, client_tests = false, review_id = "" }
}

variable "allow_xmlrpc_integration" {
  description = "Set only after confirming fixed vendor egress and origin authentication."
  type        = bool
  default     = false
}

variable "xmlrpc_vendor_ip" {
  type        = string
  description = "The verified vendor's single egress IPv4 address."
  default     = "192.0.2.254"
  validation {
    condition     = can(cidrnetmask("${var.xmlrpc_vendor_ip}/32"))
    error_message = "Use a single IPv4 address."
  }
}

locals {
  auth_tuned       = contains(var.edge_controls, "auth_tuned")
  wp_method        = contains(var.edge_controls, "wp_post") ? "" : " and http.request.method eq \"GET\""
  api              = "http.host eq \"api.learnapp.example\""
  blog             = "http.host eq \"www.learnapp.example\""
  xmlrpc_exception = var.allow_xmlrpc_integration ? " and ip.src ne ${var.xmlrpc_vendor_ip}" : ""
}

resource "cloudflare_ruleset" "custom_waf" {
  zone_id     = var.zone_id
  name        = "learnapp custom WAF"
  description = "Custom firewall rules"
  kind        = "zone"
  phase       = "http_request_firewall_custom"

  lifecycle {
    precondition {
      condition = var.temporary_abuse_blocks || (
        var.retirement_checks.login_step_up && var.retirement_checks.voucher_limit &&
        var.retirement_checks.client_tests && length(trimspace(var.retirement_checks.review_id)) > 0
      )
      error_message = "Record account protection, client checks and review approval before retiring temporary blocks."
    }
  }

  rules {
    description = "Reject JNDI lookup markers on the observed API search path"
    expression  = "(${local.api} and http.request.uri.path eq \"/api/v1/search\" and lower(http.user_agent) contains \"jndi:\")"
    action      = "block"
    enabled     = contains(var.edge_controls, "search")
  }

  rules {
    description = "Deny executable PHP paths under WordPress uploads"
    expression  = "(${local.blog} and starts_with(lower(http.request.uri.path), \"/blog/wp-content/uploads/\") and lower(http.request.uri.path) contains \".php\")"
    action      = "block"
    enabled     = contains(var.edge_controls, "uploads")
  }

  rules {
    description = "Deny WordPress XML-RPC except a verified integration"
    expression  = "(${local.blog} and lower(http.request.uri.path) contains \"/xmlrpc.php\"${local.xmlrpc_exception})"
    action      = "block"
    enabled     = contains(var.edge_controls, "xmlrpc")
  }

  rules {
    description = "Challenge interactive WordPress login outside office"
    expression  = "(${local.blog} and http.request.uri.path eq \"/blog/wp-login.php\" and not ip.src in {192.0.2.0/28}${local.wp_method})"
    action      = "managed_challenge"
    enabled     = true
  }

  rules {
    description = "Block observed login and voucher abuse sources"
    expression  = "(${local.api} and ((http.request.uri.path eq \"/api/v1/auth/login\" and ip.src in {198.51.100.100/30 198.51.100.104/29 198.51.100.112/28 198.51.100.128/27}) or (http.request.uri.path eq \"/api/v2/vouchers/check\" and ip.src eq 198.51.100.77)))"
    action      = "block"
    enabled     = var.temporary_abuse_blocks
  }
  rules {
    description = "Block sanctioned countries"
    expression  = "(ip.src.country in {\"KP\" \"IR\" \"SY\" \"CU\"})"
    action      = "block"
    enabled     = true
  }

  rules {
    description = "Block dotfiles"
    expression  = "(http.request.uri.path contains \"/.env\") or (http.request.uri.path contains \"/.git\")"
    action      = "block"
    enabled     = true
  }

  rules {
    description = "Block wp-config probes"
    expression  = "(http.request.uri.path contains \"wp-config\")"
    action      = "block"
    enabled     = true
  }

  rules {
    description = "Block WebDAV methods"
    expression  = "(http.request.method in {\"PROPFIND\" \"MKCOL\" \"COPY\" \"MOVE\"})"
    action      = "block"
    enabled     = true
  }

  rules {
    description = "Block legacy API v0"
    expression  = "(starts_with(http.request.uri.path, \"/api/v0/\"))"
    action      = "block"
    enabled     = true
  }

  rules {
    description = "Block PHP outside WordPress"
    expression  = "(http.request.uri.path contains \".php\" and not starts_with(http.request.uri.path, \"/blog/\"))"
    action      = "block"
    enabled     = true
  }
}

resource "cloudflare_ruleset" "rate_limit" {
  zone_id = var.zone_id
  name    = "learnapp rate limits"
  kind    = "zone"
  phase   = "http_ratelimit"

  rules {
    description = "Authentication flood backstop"
    expression  = "(${local.api} and starts_with(http.request.uri.path, \"/api/v1/auth/\"))"
    action      = "block"
    ratelimit {
      characteristics     = ["cf.colo.id", "ip.src"]
      period              = local.auth_tuned ? 10 : 60
      requests_per_period = local.auth_tuned ? 60 : 30
      mitigation_timeout  = local.auth_tuned ? 60 : 600
    }
    enabled = !var.pause_auth_rate
  }

  rules {
    description = "Voucher check flood backstop"
    expression  = "(${local.api} and http.request.uri.path eq \"/api/v2/vouchers/check\")"
    action      = "block"
    ratelimit {
      characteristics     = ["cf.colo.id", "ip.src"]
      period              = 10
      requests_per_period = 12
      mitigation_timeout  = 60
    }
    enabled = contains(var.edge_controls, "voucher_rate")
  }
}
