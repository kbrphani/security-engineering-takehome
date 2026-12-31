# Edge traffic and network paths — evidence

The findings include the results. These optional steps refer to the original exercise files and local checks. Source captures stay private.

## E01

**A PHP file in WordPress uploads returned system details**

1. Run [the grouping query](../FINDINGS.md#evidence-queries) on the original request log. Find the Uploads group and confirm all 16 rows point to cache.php.
2. Read the notes on lines 5, 110 and 125. Compare the process name, system details and upload result with an ordinary image response.
3. Count the notes by type. Look for four identity results, three system details, six configuration snippets and three accepted uploads.

## E02

**Search requests triggered database errors**

1. Run [the grouping query](../FINDINGS.md#evidence-queries). Select the SQL group from 203.0.113.200. Compare the API and blog paths separately.
2. Count status and responseNote together. The API produced 12 column-count errors and six syntax errors. The blog blocked three requests.
3. Open zone.tf at lines 43–47. Match the API path prefix to the skipped managed-firewall phase.

## E03

**File path probes reached API search**

1. Run [the grouping query](../FINDINGS.md#evidence-queries). Filter the decoded search terms using its Traversal group.
2. Compare the paths and the firewall action. Eleven API requests skipped inspection. The blog blocked the other three.
3. Read responseNote for each API match. Check that every successful status corresponds to an empty result.

## E04

**Lookup probes appeared in search and browser headers**

1. Run [the grouping query](../FINDINGS.md#evidence-queries). Group decoded query values as JNDI. Count seven API responses with 400 and four blocked blog requests.
2. Look at the userAgent check separately. Confirm the marker appears in 46 headers from the same address.
3. Compare the request numbers before combining results. The header hits overlap the SQL, file path and JNDI groups.

## E05

**Four logins succeeded during a wave of failures**

1. Use the Login group in [the grouping query](../FINDINGS.md#evidence-queries). Group by clientIP and confirm 60 distinct addresses, each with 15 requests.
2. Count the application outcomes separately from the firewall decision. Verify 896 failures and four successes.
3. Check lines 1002, 1327, 1337 and 1573 for login success. Preserve the timestamps for an account-level review.

## E06

**The voucher check reveals which codes work**

1. Filter the Vouchers group for 198.51.100.77. Confirm all requests went to the same check endpoint.
2. Read the valid field inside responseNote. Count 130 true and 510 false results instead of counting HTTP status codes.
3. Sort by time. [The grouping query](../FINDINGS.md#evidence-queries) shows at most two checks in ten seconds. Compare the path with the original authentication-only rate rule.

## E07

**The WordPress challenge covered only the login page**

1. Open zone.tf at lines 138–144. Find the condition that restricts the rule to GET.
2. Group the WP login rows by method and firewall action. All 12 GET requests failed the challenge.
3. Read the 260 POST response notes. Each 200 response describes the login page returning after an incorrect password.

## E08

**WordPress accepted batches of password checks**

1. Open zone.tf at lines 57–60. Check the enabled flag and the comment about a plugin.
2. Run the XML-RPC group in [the grouping query](../FINDINGS.md#evidence-queries). Count POST requests to the blog route and group by source.
3. Read the inner fault code. Multiply 150 by the approximate batch size of 500. Keep that total as an estimate.

## E09

**The firewall stopped 30 probes for private files and old routes**

1. Run the Recon group in [the grouping query](../FINDINGS.md#evidence-queries). Select rows matched by the four named firewall rules.
2. Count requests by path. Combine the two environment paths and the Git path to get 16 hidden-file requests.
3. Add six old API requests, four backup probes and four PHP information probes. Confirm all 30 were blocked with 403.

## E10

**Media URLs contain an access token**

1. Select the Media group in [the grouping query](../FINDINGS.md#evidence-queries). Keep only the path, status and query parameter names.
2. Parse the query string locally. Count requests that contain access_token without displaying the token.
3. Compare that count with the number of media requests. Both totals must be 207. Include blocked requests in the count.

## E11

**A firewall rule blocked the Android downloader**

1. Read the client exception in CONTEXT.md lines 22–23. Compare it with the rule at zone.tf lines 65–68.
2. Filter the Media group. Check whether userAgent starts with okhttp/ and group by status.
3. Compare lines 11 and 12. Confirm the full group has 85 blocked requests with the prefix and 122 successful requests without it.

## E12

**One shared address hit the login limit**

1. Filter login requests from 203.0.113.150 and sort by time. Compare the first and last timestamps.
2. Read lines 348 and 349. The first returns 200. The next returns 429 two seconds later.
3. Check the counter settings in zone.tf. The existing limit is 30 requests per minute for an address at a Cloudflare location.

## N01

**The public load balancer accepts direct requests**

1. Start in network/CURRENT.md lines 11–18. Follow the public AWS route to both services.
2. Find alb_public in network/alb-sg.tf. Inspect the incoming rule for TCP port 443.
3. Compare the allowed source with the QA note on line 32. A source of 0.0.0.0/0 includes every IPv4 address.

## N02

**The blog exposes web and remote administration ports**

1. Read the blog description in network/CURRENT.md lines 20–23 and 33.
2. Open the wp_blog group. Match the three incoming rules to ports 80, 443 and 22.
3. Read the source range in each block. Confirm all three allow every IPv4 address. Keep outbound rules out of this count.

## N03

**Cloudflare does not verify the origin certificate**

1. Read the TLS description on line 31 of network/CURRENT.md.
2. Compare the stated mode with [Cloudflare’s certificate checks](https://developers.cloudflare.com/ssl/origin-configuration/ssl-modes/full/). Find the difference between Full and Full (strict).
3. Record the configured mode. A deployment check must still prove that the replacement origin passes hostname and certificate validation.

## N04

**Support staff rely on a password alone**

1. Follow the admin hostname to its destination on lines 16–18.
2. Read the login description and check whether it mentions a second factor.
3. Compare the support group on line 34 with the available Google Workspace accounts. List the staff who should keep access during migration.

## N05

**The blog uses an unsupported PHP branch**

1. Open the WordPress row in the Part 1 inventory. Record the runtime branch and update practice.
2. Compare that branch with the [PHP support history](https://www.php.net/eol.php). Find the end date of 31 December 2025.
3. Compare the date with the July 2026 log sample. Check for separately maintained packages before deciding the exact patch status.

## N06

**The ingress controller may be retired**

1. Find the controller label in network/CURRENT.md line 16.
2. Compare the name to the [Kubernetes retirement notice](https://kubernetes.io/blog/2026/04/22/kubernetes-v1-36-release/). The community project retired on 24 March 2026.
3. Look for a deployment image in the handoff. None is supplied for this controller. Keep this as a verification item until cluster inventory is available.

## N07

**The QA hostname needs a certificate check**

1. Read line 31 for the name on the certificate. Read line 32 for the hostname used by the QA builds.
2. Compare the two domain suffixes. The wildcard for the company domain does not cover an AWS hostname.
3. Check whether the handoff gives a second certificate or a QA hostname override. It supplies neither. Request the client configuration before closing this check.
