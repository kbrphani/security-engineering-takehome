mock_provider "cloudflare" {}

variables {
  account_id      = "00000000000000000000000000000000"
  team_name       = "example"
  google_idp_id   = "test-idp"
  staff_groups    = { support = "test-support", marketing = "test-marketing" }
  private_origins = { api = "api.internal", admin = "admin.internal", blog = "blog.internal" }
  connector_secrets = {
    api   = base64encode(join("", [for i in range(32) : "a"]))
    blog  = base64encode(join("", [for i in range(32) : "b"]))
    admin = base64encode(join("", [for i in range(32) : "c"]))
  }
}

run "prepare_without_dns_change" {
  command = plan
  assert {
    condition     = length(cloudflare_record.route) == 0 && length(cloudflare_zero_trust_access_application.staff) == 3 && length(cloudflare_zero_trust_tunnel_cloudflared_config.origin) == 3
    error_message = "Prepare the routes without redirecting live clients."
  }
  assert {
    condition = alltrue([for k, route in cloudflare_zero_trust_tunnel_cloudflared_config.origin :
      route.config[0].ingress_rule[1].service == "http_status:404" &&
      route.config[0].ingress_rule[0].origin_request[0].no_tls_verify == false &&
      route.config[0].ingress_rule[0].hostname == local.hosts[k] &&
      length(route.config[0].ingress_rule[0].origin_request[0].access) == (k == "admin" ? 1 : 0)
    ])
    error_message = "Check the hostname, origin TLS, admin token validation and default denial."
  }
  assert {
    condition     = length(cloudflare_ruleset.custom_waf.rules) <= 20 && length(cloudflare_ruleset.rate_limit.rules) == 2
    error_message = "Check Pro rule limits."
  }
}
run "reject_early_removal" {
  command = plan
  variables {
    temporary_abuse_blocks = false
  }
  expect_failures = [cloudflare_ruleset.custom_waf]
}
run "reviewed_cutover_and_rollback" {
  command = plan
  variables {
    temporary_abuse_blocks = false
    retirement_checks      = { login_step_up = true, voucher_limit = true, client_tests = true, review_id = "test-only" }
    dns_routes = {
      admin = { previous_type = "A", previous_target = "192.0.2.8", use_tunnel = true }
      api   = { previous_type = "A", previous_target = "192.0.2.9", use_tunnel = false }
    }
  }
  assert {
    condition     = cloudflare_record.route["admin"].type == "CNAME" && cloudflare_record.route["admin"].proxied && cloudflare_record.route["api"].content == "192.0.2.9" && !cloudflare_ruleset.custom_waf.rules[4].enabled
    error_message = "Only the selected origin should move. The reviewed block should be retired."
  }
}
