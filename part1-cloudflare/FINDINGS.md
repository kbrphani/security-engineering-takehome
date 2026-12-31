# Edge findings

**Treat the WordPress host as compromised.** The first suspicious PHP response appears at 01:28:30 UTC on 7 July. Over the next seven days, the same file returned process identity, host details and configuration snippets. Preserve the host and isolate it while serving a clean copy of the blog. The initial entry point is unknown.

The six configuration notes warrant a credential review. In `http-requests.jsonl`, lines 261, 274 and 1711 mention `DB_PASSWORD`. Lines 397, 1918 and 2159 mention `AWS_ACCESS_KEY_ID` and `DB_HOST`. The notes show ellipses in place of values. They cannot establish what the caller saw. Identify the database account and AWS identity available to the host, review access logs and replace exposed credentials from a clean system.

## What the edge allowed

All counts refer to the 2,703 sampled requests from 7–13 July 2026 UTC. Locations below are paths on `api.learnapp.example` or, for `/blog/`, `www.learnapp.example`. Each case links to three checks against the original material. The exercise author supplied `responseNote` summaries. These are the only evidence of response content.

| Description | Location | Impact and edge decision | Recommendation | PoC from the sample |
|---|---|---|---|---|
| [E01](evidence/README.md#e01) **High · Likely web shell** | `/blog/wp-content/uploads/2026/07/cache.php` | All 16 returned 200. Notes describe 4 identity responses, 3 kernel responses, 6 configuration snippets and 3 accepted uploads. Continued host access is a credible risk. | Snapshot and rebuild the host. Rotate reachable credentials, review AWS activity, patch plugins and disable execution in uploads. | Filter `Uploads`. Check lines 5–2627 for the 16 matches from `198.51.100.210` and `.211`, AS64504. Review `responseNote` locally. |
| [E02](evidence/README.md#e02) **High · SQL injection attempts** | `/api/v1/search` and `/blog/` | The API skipped managed WAF on 18 SQL probes. All returned 500 with database errors. Data extraction remains unconfirmed. Managed WAF blocked all 3 blog queries. | Remove the API skip. Parameterize search, return generic errors and check database audit logs. | Select `SQL` in the query below. Group the 18 API response notes into 12 column-count and 6 syntax errors. |
| [E03](evidence/README.md#e03) **Medium · Path traversal probes** | Same search and blog routes | 11 API requests skipped inspection and returned 200 with empty results. Three blog probes were blocked. A successful file read is unproven. | Keep search input out of file paths. If file access is required, resolve approved identifiers under a fixed directory and verify containment. | Select `Traversal` and compare the status with the response note. An empty search result accounts for each API 200. |
| [E04](evidence/README.md#e04) **Medium · JNDI probes** | Search, blog and user-agent headers | Seven API query probes skipped WAF and returned 400. Four blog queries were blocked. Any callback or vulnerable logging component remains unconfirmed. | Check the API and log pipeline for affected libraries. Review DNS and egress records and restrict unnecessary outbound access. | Count `JNDI` query results, then check headers separately. All 46 requests from `203.0.113.200`, AS64502, carried the header marker. |
| [E05](evidence/README.md#e05) **High · Suspected credential stuffing** | `/api/v1/auth/login` | 60 IPs made 15 attempts each. All 900 passed the edge. The app rejected 896 and accepted 4. Different account holders or takeovers cannot be inferred from the sample. | Review the four sessions, revoke suspicious sessions and require step-up verification. Track failures by account across networks. | Filter `Login` on AS64501. Verify lines 1002, 1327, 1337 and 1573 against the identity logs when available. |
| [E06](evidence/README.md#e06) **Medium · Voucher enumeration** | `/api/v2/vouchers/check` | All 640 POSTs returned 200. The app distinguished 130 valid results from 510 invalid ones. Redemption and financial loss are unknown. | Require an eligible account, limit attempts per account and check redemption history. | Filter `Vouchers`. Count the boolean in `responseNote` for `198.51.100.77`, AS64503. |
| [E07](evidence/README.md#e07) **Medium · WordPress password guessing** | `/blog/wp-login.php` | All 12 GET challenges failed. All 260 POSTs passed and returned an incorrect-password page with status 200. | Protect both methods, require staff MFA and review successful WordPress sessions. | Group `WP login` by method and note for `203.0.113.45` and `.46`, AS64500. Compare original rule 13, lines 138–144. |
| [E08](evidence/README.md#e08) **Medium · XML-RPC multicalls** | `/blog/xmlrpc.php` | The same two IPs sent 150 POSTs. All passed. At about 500 subcalls each this represents roughly 75,000 attempted checks. The notes report faults throughout. | Disable multicall. Block XML-RPC unless the plugin owner demonstrates a required, authenticated integration. | Filter `XML-RPC`. Compare outer 200 responses with the inner 403 faults. Original rule 3 was disabled at `zone.tf:60`. |
| [E09](evidence/README.md#e09) **Low · File and legacy route probes** | `/.env`, `/api/.env`, `/.git/config`, `/api/v0/users`, `/blog/wp-config.php.bak`, `/phpinfo.php` | The edge blocked all 30 probes. Direct traffic sits outside this sample. | Keep these denials. Remove private files and obsolete handlers at the origin. | Group `Recon` by path. AS14061, AS16509 and AS396982 account for 16 dotfile, 6 legacy, 4 config and 4 PHP info probes. |

![Local query results for the 46 probes, grouped by query type and destination](evidence/search.png)

The header marker overlaps all three query categories. Counting it as another 46 attacks would double the total. The blog records identify only the managed ruleset, so the triggering field is unknown.

## Where customers were blocked

| Description | Location | Impact | Recommendation | PoC from the sample |
|---|---|---|---|---|
| [E11](evidence/README.md#e11) **High · Android downloads** | `/api/v1/media/download`, original `zone.tf:63–69` | All 85 plain okhttp downloader requests received the block page. The other 122 succeeded. | Remove the UA block and retain managed inspection. Test a production Android download before rollout. | Group `Media` by UA prefix and status. The exception is documented in `CONTEXT.md:22–23`. |
| [E12](evidence/README.md#e12) **High · Shared login address** | `/api/v1/auth/login`, original `zone.tf:194–204` | At 07:00 UTC on 9 July, `203.0.113.150` had 30 successes then 14 rate limits within 55 seconds. The timing and app versions fit the school NAT scenario. IP ownership is unknown. | Use an emergency flood limit plus account-specific controls. Monitor retries between 06:00 and 10:00 UTC. | Filter `Shared IP`. Lines 348–349 show the transition from 200 to 429. Compare `CONTEXT.md:25`. |

![Offline request groups and HTTP status counts for the sample](evidence/outcomes.png)

## Rate limiting

The supplied rule covers `/api/v1/auth/` only. The tuned profile keeps that scope on the API host and raises the flood threshold to **60 requests per 10 seconds**. Even all 44 sampled requests from the shared address would fit in one window. Distributed login abuse still needs the account controls above.

The second slot, when enabled, protects vouchers at **12 requests per 10 seconds**, allowing a short burst of retries. Both rules block for 60 seconds and count per IP and data center. These are starting thresholds. The voucher source peaked at **two** per rolling ten seconds, so rate limiting alone would miss the entire observed campaign. Use a temporary path-specific block while the application adds account checks. Confirm full-traffic baselines in staging. [Cloudflare rate limiting](https://developers.cloudflare.com/waf/rate-limiting-rules/)

### What the proposed rules would change

The projections below assume all six [rollout controls](ROLLOUT.md) are enabled. I ran [replay.py](replay.py) against the original request log with Python 3.12. The peaks group sampled requests by IP across all data centers. The projection covers the named rules only. Cloudflare and the app still need staging tests.

| Traffic | Original result | Expected with the changes | Without the temporary block |
|---|---|---|---|
| 900 login attempts | 4 succeeded, 896 failed | All 60 addresses match the login block | Peak 3 per 10 seconds. The limit misses them. |
| 640 voucher checks | 130 valid results | All match the voucher block | Peak 2. Account checks must stop enumeration. |
| 36 API search probes | Managed inspection skipped | All carry the blocked JNDI header marker | Header check stays active. Other requests still need managed inspection and safe search code. |
| 44 shared logins | 14 rate limited | Peak 8, outside the block | Below the new threshold |
| 85 Android downloads | All blocked | The blocking user-agent rule is removed | Verify actual downloads on supported clients |

Run `python3 replay.py /path/to/http-requests.jsonl` from this directory for the counts. The sample lacks account identities. It cannot prove how many requests an account policy would reject.

## Tokens in media URLs

All 207 media URLs contain `access_token`. [E10](evidence/README.md#e10) shows how I counted them without printing values.
TLS still leaves URLs visible to edge and origin logs, analytics and client history. Restrict historical log access and review possible reuse.
Move to a bearer header in the next client release. Until migration, accept short-lived lesson-scoped tokens and revoke exposed ones where possible.
Omit query values from telemetry at every hop, bypass shared caching for authorized media and send `Referrer-Policy: no-referrer`.

## Evidence queries

1. Open the original `part1-cloudflare` directory from the exercise package. The submitted Terraform describes the proposed changes.
2. Run the Python 3.11+ query below beside `http-requests.jsonl`. It counts records locally and omits raw URLs, tokens and response text.
3. Compare the results with the PoC column. For a content check, use the matching record numbers and the supplied response notes.

<details>
<summary>Show the exact offline grouping query</summary>

```python
from collections import Counter, deque
from datetime import datetime
from urllib.parse import parse_qs
import json

with open("http-requests.jsonl") as source:
    rows = [json.loads(line) for line in source]

def family(r):
    value = parse_qs(r["query"].lstrip("?")).get("q", [""])[0].lower()
    if "../" in value:
        return "Traversal"
    if "jndi:" in value:
        return "JNDI"
    if "union select" in value or " or " in value:
        return "SQL"
    return "Other"

probes = [r for r in rows if r["clientIP"] == "203.0.113.200"]
print(Counter((family(r), r["path"], r["securityAction"], r["status"]) for r in probes))
print("JNDI user agents", sum("jndi:" in r["userAgent"].lower() for r in rows))
groups = {
    "Uploads": lambda r: r["path"].startswith("/blog/wp-content/uploads/") and r["path"].endswith(".php"),
    "Login": lambda r: r["path"] == "/api/v1/auth/login" and r["clientASN"] == 64501,
    "Shared IP": lambda r: r["path"] == "/api/v1/auth/login" and r["clientIP"] == "203.0.113.150",
    "Vouchers": lambda r: r["path"] == "/api/v2/vouchers/check",
    "WP login": lambda r: r["path"] == "/blog/wp-login.php",
    "XML-RPC": lambda r: r["path"] == "/blog/xmlrpc.php",
    "Recon": lambda r: r["securityRule"] in {"Block dotfiles", "Block legacy API v0",
                                            "Block wp-config probes", "Block PHP outside WordPress"},
    "Media": lambda r: r["path"] == "/api/v1/media/download",
}
for name, match in groups.items():
    hits = [r for r in rows if match(r)]
    print(name, len(hits), min(r["ts"] for r in hits), max(r["ts"] for r in hits))
    print(len({r["clientIP"] for r in hits}), Counter(r["clientASN"] for r in hits))
    print(Counter((r["path"], r["method"], r["securityAction"], r["status"]) for r in hits))
    if name == "Media":
        print(Counter(("access_token" in parse_qs(r["query"].lstrip("?")),
                       r["userAgent"].startswith("okhttp/"), r["status"]) for r in hits))
    if name == "Login":
        print([i for i, r in enumerate(rows, 1) if match(r) and r["responseNote"] == "login success"])
    if name == "Vouchers":
        print(Counter(json.loads(r["responseNote"])["valid"] for r in hits))
        window = deque()
        peak = 0
        for now in sorted(datetime.fromisoformat(r["ts"]) for r in hits):
            while window and (now - window[0]).total_seconds() >= 10:
                window.popleft()
            window.append(now)
            peak = max(peak, len(window))
        print("Peak in ten seconds", peak)
```

</details>

## Firewall rule changes

The fully enabled [zone configuration](zone.tf) uses **11 of 20 custom rules and both rate-limit slots**. Manage both rulesets in place and retain the existing zone-level managed ruleset.

- Remove #1 and #9. Neither office staff nor verified bots need a blanket skip of later custom rules. Office IPs only bypass the interactive login challenge.
- Remove #2 and #4. Restore managed API inspection and stop blocking the Android downloader by user agent. Add a permanent search header check, the uploads denial and temporary blocks for specific sources and paths.
- Replace #3 with a blog-only XML-RPC denial. Extend #13 to POST. Test home and office login, including form submission.
- Remove #6 and #16. The coarse threat score and empty-agent checks had no observed benefit in this sample and could interfere with native clients.
- Retire #10, #11 **and #12**, the three dated address lists, after checking recent full logs. Remove disabled #17. The new login ranges cover exactly the 60 observed addresses, `198.51.100.100–159`. I expanded the four CIDRs locally and matched their address set to all 60 observed IPs. These addresses accounted for exactly 900 requests in the sample, all on the login path. Keep them through the [retirement checks](ROLLOUT.md).
- Keep #5, #7, #8, #14, #15 and #18. The last rule excludes the blog, which is why uploads need their own denial.
