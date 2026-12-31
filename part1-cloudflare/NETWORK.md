# Put the origins behind the edge

The ALB accepts public HTTPS. Its AWS hostname is already used by QA and its public wildcard certificate helps identify the origin. This path reaches API ingress and exposes the admin route outside Cloudflare. The blog IP accepts HTTP and HTTPS directly and SSH from anywhere. Proxied DNS leaves all of those paths open. The edge currently accepts unverified origin certificates in Full mode, and admin uses local passwords without MFA. The source handoff records this in `network/CURRENT.md:11–33`. Its security groups allow it in `network/alb-sg.tf:22–28,43–65`.

```text
Internet clients -> Cloudflare WAF -> API Tunnel  -> private ALB 443 -> public API pods
                 -> Cloudflare WAF -> Blog Tunnel -> private blog 443
                 -> Cloudflare     -> static hosting (provider-managed)
Support -> Google SSO + MFA -> Cloudflare Access -> Admin Tunnel -> private admin ALB -> admin pods
Marketing -> Google SSO + MFA -> Access on WP login/admin -> Blog Tunnel
Agency -> named, logged SSM sessions on approved request -> private blog host
                       | Cloudflare edge / AWS VPC boundary |
```

Use distinct connector security groups and redundant connector instances in separate AZs. The network Terraform defines the target groups. Attach them during the migration to **new internal** ALBs and a clean private blog instance. Remove the old public endpoint after cutover. Do not leave the old group attached alongside a new one. Only the admin ALB routes to admin workloads. The API ALB has no admin virtual host or admin target. Permit outbound TCP 7844 from each connector to the official Tunnel ranges, plus the private HTTPS link to its assigned origin. Provision routes, DNS, and Access policies through Zero Trust as part of the cutover. Store connector credentials in the platform secret store. Require origin certificate validation with the correct SNI and TLS name. Put the remaining proxied static origin on strict TLS where supported. [Cloudflare Tunnel firewall requirements](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/tunnel-with-firewall/)

Give support only its Google group in Access, use a short session and validate the Access JWT audience on the admin path. Keep admin authorization in the app. Protect WordPress login and admin paths for office and home users. Inventory public plugin callbacks and give each required callback its own constrained policy before protecting admin routes. Use SSM interface endpoints and a narrowly scoped instance role for blog administration. QA moves to an Access-protected staging hostname. An AWS hostname is no longer a supported entry point.

I chose tunnels over maintaining an allowlist of Cloudflare egress ranges on public origins. The allowlist is a smaller cutover, but still requires a separate origin-authentication control and a safe range-update process. Tunnels remove Internet-facing listeners and add connector availability, credentials and monitoring to the platform team's responsibilities.
