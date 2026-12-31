# Edge findings

Start with the WordPress host. The exercise’s response notes describe command output under the web server account and snippets of configuration. That is enough to treat the host as compromised during response. Host logs and a disk snapshot would establish persistence and the initial entry point. Blocking the route buys time for incident response. Assume credentials reachable from the host are exposed until incident response establishes their scope.

| Severity | What happened | What the edge did | What I would do at the origin |
|---|---|---|---|
| High | **WordPress web shell.** Two IPs from AS64504 (`198.51.100.210`, `198.51.100.211`) made 16 requests to a PHP file under uploads. The notes show 4 process-identity responses, 3 kernel responses, 3 accepted binary uploads and 6 responses with snippets of database or environment configuration. | All 16 returned 200 and were allowed. | Isolate and snapshot the VM, preserve logs, investigate lateral movement and persistence, rotate credentials reachable from the host, and restore on a clean patched image. Deny script execution under uploads. The upload vector remains unknown. |
| High | **API search injection.** One DE address, `203.0.113.200` (AS64502), sent 36 search requests with SQL-like queries. Eighteen returned database errors, 11 returned 200 with an empty result, and 7 returned 400. | All 36 hit the API WAF skip. The database error notes are consistent with unsafe input handling. Verify the query code and database logs to confirm the mechanism. The sample contains no confirmed data disclosure. | Parameterize search, remove database diagnostics from client responses and review database access logs and service grants. |
| Medium | **JNDI probes.** The same source sent a JNDI lookup string in the user agent on all 36 API search requests and 10 blog requests. This overlaps the SQL injection cohort. | All 10 blog requests were blocked by managed WAF. The API requests skipped it. A vulnerable Java component or outbound callback is unconfirmed. | Check the API and log processing dependency inventory and outbound DNS/network logs. Patch any affected component and restrict egress. |
| High | **Distributed credential stuffing.** On 10 July, AS64501 sent 900 login attempts across 60 addresses. 896 were rejected by the app and four returned “login success.” | The edge allowed all 900. The successes are possible account takeovers. | Investigate the four sessions with the identity team, revoke affected sessions, notify verified account owners as appropriate, and add account-keyed failed-login controls, breached-password screening and step-up authentication. |
| Medium | **Voucher enumeration.** One SG address, `198.51.100.77` (AS64503), made 640 voucher checks. 130 said valid and 510 said invalid. | All 640 passed. The endpoint acts as an oracle. A valid response alone does not establish redemption or loss. | Require an authenticated entitlement to check a voucher, limit attempts per account, alert on failures and check redemption records before revoking codes. |
| Medium | **WordPress password guessing.** Two NL addresses (`203.0.113.45–46`, AS64500) sent 260 login POSTs and 12 GETs. The POST response notes show incorrect passwords. | All POSTs passed. All 12 GET challenges failed. | Put staff login and admin behind identity-based access with MFA, preserve agency access through named accounts, and review WordPress authentication logs. |
| Medium | **XML-RPC amplification.** The same two sources sent 150 multicall POSTs. The response notes suggest about 500 subcalls each, or roughly 75,000 authentication checks. | All passed the edge. The subcalls returned fault 403. | Disable multicall or retire the plugin. Default to blocking XML-RPC at the edge. Reopen only for a confirmed integration with fixed egress and origin-side restrictions. |
| Low | **Reconnaissance.** Across AS14061, AS16509 and AS396982, 16 dotfile, 6 legacy API, 4 WordPress config and 4 PHP info requests probed common exposure points. | All 30 blocked; direct-origin traffic is outside these logs. | Exclude dotfiles and backups from deploy artifacts and retire the old route at the application. |
| High | **Customer impact.** All 85 media requests with the known plain Android downloader user agent were blocked. The remaining 122 media requests got 200. A separate login burst from an IP consistent with a school NAT `203.0.113.150` got 30 successes and 14 rate limits within 55 seconds. | The UA heuristic and low login cap hit legitimate traffic. | Remove the generic UA block and use a higher emergency IP cap with account-level protection. |

The voucher gap uses the second Pro rate-limit slot. The narrow host/path counter starts at **12 requests per 10 seconds**, with a 60-second mitigation. It catches bursts while leaving room for ordinary retries. The observed source peaked at two requests in any rolling 10-second window across the sampled records, so the temporary source block and the account-level controls address the observed low-and-slow pattern. Replay the actual sample and use full staging/production baselines before treating any proposed threshold as tuned. Login uses **60 per 10 seconds** on the exact login route as a coarse flood backstop. The 44-request school sample fits below that ceiling even if it clusters into one window. Count by IP and colo, with no method, IP, UA or response predicate in either rate rule. [Cloudflare rate limiting availability](https://developers.cloudflare.com/waf/rate-limiting-rules/)

## Tokens in media URLs

- TLS protects traffic in transit. Query strings can still enter edge, origin, analytics, crash and referrer logs.
- Move the token to an Authorization header in v6. Keep old clients working during migration with short-lived, narrowly scoped tokens.
- Until then, omit the parameter or the entire query from logs and telemetry at every hop. Exclude authenticated media from shared caching and send `Referrer-Policy: no-referrer`.
- Review past exposure and revoke affected tokens where still usable. Confirm redaction before retiring query-token compatibility.

## Evidence queries

Run from the provided `part1-cloudflare` folder. This groups the original 2,703 sampled records without printing query values or raw user agents.

```python
import collections as c
import json
from datetime import datetime
from urllib.parse import parse_qs

with open("http-requests.jsonl") as source:
    rows = [json.loads(line) for line in source]

groups = {
    "uploads": lambda r: r["path"].startswith("/blog/wp-content/uploads/") and r["path"].endswith(".php"),
    "SQL": lambda r: r["path"] == "/api/v1/search" and r["clientASN"] == 64502,
    "JNDI": lambda r: "jndi:" in r["userAgent"].lower(),
    "distributed login": lambda r: r["path"] == "/api/v1/auth/login" and r["clientASN"] == 64501,
    "school": lambda r: r["path"] == "/api/v1/auth/login" and r["clientIP"] == "203.0.113.150",
    "vouchers": lambda r: r["path"] == "/api/v2/vouchers/check",
    "WP login": lambda r: r["path"] == "/blog/wp-login.php",
    "XML-RPC": lambda r: r["path"] == "/blog/xmlrpc.php",
    "recon": lambda r: r["securityRule"] in {"Block dotfiles", "Block legacy API v0",
                                            "Block wp-config probes", "Block PHP outside WordPress"},
    "media": lambda r: r["path"] == "/api/v1/media/download",
}
voucher_times = sorted(
    datetime.fromisoformat(r["ts"]) for r in rows if groups["vouchers"](r)
)
window = c.deque()
peak = 0
for now in voucher_times:
    while window and (now - window[0]).total_seconds() >= 10:
        window.popleft()
    window.append(now)
    peak = max(peak, len(window))
print("Voucher peak per rolling ten seconds:", peak)

for name, match in groups.items():
    hits = [r for r in rows if match(r)]
    print(name, len(hits), min(r["ts"] for r in hits), max(r["ts"] for r in hits))
    print("sources", len({r["clientIP"] for r in hits}), c.Counter(r["clientASN"] for r in hits))
    print(c.Counter((r["host"], r["path"], r["method"], r["securityAction"], r["status"],
                     r["securityRule"], r["responseNote"]) for r in hits))
    if name == "media":
        print(c.Counter(("access_token" in parse_qs(r["query"].lstrip("?")),
                         r["userAgent"].startswith("okhttp/"), r["status"]) for r in hits))
```

## Firewall rule changes

Ten custom rules and two rate-limit rules remain. The two rulesets should be managed in place using the existing Terraform state. Keep the zone's existing managed WAF entry point enabled.

- Removed #1 and #9. Office staff and verified bots no longer skip the rest of the custom rules. The office range only exempts the interactive WP challenge.
- Removed #2 and #4. The managed WAF now sees API requests, and a generic UA match no longer blocks the Android downloader.
- Replaced #3 with a blog-only, default-deny XML-RPC rule. Extended #13 to login POSTs. Once Access protects login, test whether a separate browser challenge is still needed and verify the POST flow.
- Removed #6 and #16. The coarse threat score and empty-agent heuristics have no demonstrated benefit in this sample and are poor fit for a mixed browser and native API.
- Removed #10, #11 and #17. The old blocks were static, stale or disabled. The new source blocks are route-scoped incident controls. Before enabling the login ASN block, verify it has no legitimate customer traffic. Fall back to the observed source addresses if it does.
- Kept #5, #7, #8, #14, #15 and #18. WordPress uploads now has its own deny rule because #18 excludes the blog path.
