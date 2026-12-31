# Put the origins behind the edge

The ALB accepts public HTTPS. Its AWS hostname is already used by QA and its public wildcard certificate helps identify the origin. This path reaches API ingress and exposes the admin route outside Cloudflare. The blog IP accepts HTTP and HTTPS directly and SSH from anywhere. Proxied DNS leaves all of those paths open. The edge currently accepts unverified origin certificates in Full mode, and admin uses local passwords without MFA. The source handoff records this in `network/CURRENT.md:11–33`. Its security groups allow it in `network/alb-sg.tf:22–28,43–65`.

```text
Internet clients -> Cloudflare WAF -> API Tunnel  -> private ALB 443 -> API pods
                 -> Cloudflare WAF -> Blog Tunnel -> private blog 443
                 -> Cloudflare     -> static hosting (provider-managed)
Support -> Google SSO + MFA -> Cloudflare Access -> Admin Tunnel -> private admin ALB -> admin pods
Marketing -> Google SSO + MFA -> Access on WP login/admin -> Blog Tunnel
Agency -> named, logged SSM sessions on approved request -> private blog host
                       | Cloudflare edge / AWS VPC boundary |
```

## How I checked the exposure

Each case links to three checks against the original material.

| Description | Location in the original package | Impact | Recommendation | PoC |
|---|---|---|---|---|
| [N01](evidence/README.md#n01) Direct API and admin traffic | `network/CURRENT.md:11–18,31–32` | The public ALB accepts traffic without edge inspection. QA explicitly uses this path. | Split the two ALBs, listeners, connectors and target security groups. Permit only their respective backends. | Trace both routes to `alb_public`. Read ingress at `alb-sg.tf:22–28` and compare its source CIDR with the QA note. |
| [N02](evidence/README.md#n02) Public blog and SSH | `network/CURRENT.md:20–23,33` | Direct web traffic avoids the WAF. SSH exposes a management service to the Internet. | Use private HTTPS and named Session Manager access. | In `alb-sg.tf:43–65`, compare the sources on ports 80, 443 and 22. All three allow every IPv4 address. |
| [N03](evidence/README.md#n03) Weak origin authentication | `network/CURRENT.md:31` | Full mode can accept an invalid origin certificate. | Use Full (strict) on proxied HTTPS origins and verify TLS names on each tunnel service. | Compare the documented mode with [Cloudflare’s certificate checks](https://developers.cloudflare.com/ssl/origin-configuration/ssl-modes/full/). |
| [N04](evidence/README.md#n04) Password-only admin | `network/CURRENT.md:16–18,34` | A stolen local password could be enough to enter the support tool. | Require Google SSO and MFA at Access. Retire standalone local login after testing recovery. | Trace the staff route to the same ALB and check the documented login method. |
| [N05](evidence/README.md#n05) Unsupported blog runtime | `CONTEXT.md:9` | PHP 8.1 lost upstream support before the July sample. The handoff gives no vendor patch history or evidence tying PHP to the incident. | Rebuild on a supported runtime. Test plugin compatibility and assign an owner for updates. | Compare the listed branch with the [PHP end-of-life table](https://www.php.net/eol.php). Upstream support ended on 31 December 2025. |
| [N06](evidence/README.md#n06) Possible retired ingress controller | `network/CURRENT.md:16` | The diagram names `ingress-nginx`. The community project stopped issuing security fixes on 24 March 2026. | If confirmed, move the routes onto a maintained controller and test path matching, redirects and forwarded headers before switching. | Compare the name with the [Kubernetes retirement notice](https://kubernetes.io/blog/2026/04/22/kubernetes-v1-36-release/). Confirm the deployed image and distribution from cluster inventory. The diagram alone cannot identify the build. |

![Local extraction of the four IPv4 ingress rules in the source handoff](evidence/origins.png)

[N07](evidence/README.md#n07) The QA route needs a TLS check. The listed certificate for `*.learnapp.example` does not cover the ALB’s AWS hostname (`network/CURRENT.md:31–32`). Verify which hostname the client validates and whether requests succeed. The handoff does not establish that QA disabled certificate checks.

The static hosting provider and its direct-access rules are unspecified. Verify provider-side origin restrictions before claiming complete coverage. The exercise supplies neither ALB logs nor live listeners. The checks above establish configuration exposure.

## Cutover requirements

Use distinct connector security groups and redundant connector instances in separate AZs. The network Terraform defines the target groups. Attach them during the migration to **new internal** ALBs and a clean private blog instance. Remove the old public endpoint after cutover. Do not leave the old group attached alongside a new one. Only the admin ALB routes to admin workloads. The API ALB has no admin virtual host or admin target. Configure the connectors for HTTP/2 over IPv4 and permit outbound TCP 7844 from each connector to the official Tunnel ranges, plus the private HTTPS link to its assigned origin. Use [routes.tf](routes.tf) for the three tunnels, ingress rules, staff Access policies and proxied DNS records. Verify private DNS resolution, target health checks on the configured port and any external blog dependencies before switching traffic. Store connector credentials in the platform secret store. Require origin certificate validation with the correct SNI and TLS name. Put the remaining proxied static origin on strict TLS where supported. [Cloudflare Tunnel firewall requirements](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/tunnel-with-firewall/)

Give support only its Google group in Access, use a short session and validate the Access JWT audience on the admin path. Keep admin authorization in the app. Protect WordPress login and admin paths for office and home users. Inventory public plugin callbacks and give each required callback its own constrained policy before protecting admin routes. Use SSM interface endpoints and a narrowly scoped instance role for blog administration. QA moves to an Access-protected staging hostname. An AWS hostname is no longer a supported entry point.

Build the new groups alongside the old ones. Keep the existing Terraform resources in the live configuration until the public endpoints drain. Reject a first-stage plan that destroys an attached group.

I chose tunnels over maintaining an allowlist of Cloudflare egress ranges on public origins. The allowlist is a smaller cutover, but still requires a separate origin-authentication control and a safe range-update process. Tunnels remove Internet-facing listeners and add connector availability, credentials and monitoring to the platform team's responsibilities.

## Route ownership and rollback

Platform supplies the account, zone, private origin names, Access team slug, Google identity provider with enforced MFA and two distinct Workspace-backed Access group IDs. Inject independent connector secrets from a protected runner. Treat encrypted state, saved plans and connector tokens as credentials. Platform runs the connectors. Only the intended hostname routes to each origin. Unknown routes return 404. The blog accepts only the documented blog path. Inventory other www routes and preserve them before cutover.

Test Access in staging before attaching production policies. Verify staff sessions and public callbacks separately because Access can take effect before DNS. Leave the DNS map empty during preparation.

### Move one hostname at a time

1. Inspect the whole record set. Support one proxied record per hostname with automatic TTL. Stop on multiple addresses, an unsafe rollback target or a record locked by another owner. Keep both clean paths healthy. Import the record at `cloudflare_record.route["admin"]` (or `api`, `blog`) using its zone and record IDs. Record the prior type and target. Start with `use_tunnel=false` and `address_on_tunnel=false`. Require no DNS change in the baseline plan.
2. **Existing CNAME.** Set `use_tunnel=true`. Allow only a proxied update to the same record ID. Revert that flag to restore its clean target.
3. **Existing A or AAAA.** [Provider 4.52.12](https://github.com/cloudflare/terraform-provider-cloudflare/blob/v4.52.12/internal/sdkv2provider/schema_cloudflare_record.go#L34-L39) replaces records when the type changes. Keep destruction protection. Set `use_tunnel=true` to request a change. Terraform retains the address and produces `pending_address_edits`. Review the proposed hostname, ID and [tunnel target](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/routing-to-tunnel/dns/). Require working connectors and a successful staging rehearsal before proceeding.
4. Pause automated reconciliation. Recheck the live ID, type, content and proxy status against the baseline. The DNS owner uses [Cloudflare’s existing-record edit](https://developers.cloudflare.com/api/resources/dns/subresources/records/methods/edit/) to change the type and target together on that ID. Preserve proxying, TTL and unrelated fields. Never delete first. If the edit is unsupported, stop and keep the working path. Read back the record and verify TLS, routing and client health. After confirming CNAME, set `address_on_tunnel=true`, review refreshed state and require a clean DNS plan with no pending edit before resuming.
5. **Rollback.** While paused, restore the saved address on the same ID if a cutover check fails. For a later rollback set `use_tunnel=false` first and review the reverse edit. Confirm the restored address and client health, then set both flags false. Refuse any replacement plan. Keep the previous origin until traffic has drained across a peak.

[Offline provider tests](../scripts/check-dns.py) check five states for all three record types, including both pending edits. The tests simulate readback. Live propagation, record conversion and failover require staging.

[Cloudflare DNS routing](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/routing-to-tunnel/dns/) · [Access path matching](https://developers.cloudflare.com/cloudflare-one/access-controls/policies/app-paths/)
