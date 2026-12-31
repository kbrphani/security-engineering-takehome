# AI assistance and verification

I used AI assistant to help analyze the exercise, draft the reports, write code and review changes. The checks below used the supplied files, local tools and GitHub Actions.

| Part | Where AI assistant helped | How I checked the work |
| --- | --- | --- |
| 1. Cloudflare | Grouped requests and drafted WAF, tunnel and network changes. | Recounted requests with Python. Tested Terraform and replayed DNS changes against synthetic state. |
| 2. Incident | Built the timeline and drafted the detection rule. | Replayed the [SQL](part2-incident/detection.sql) in SQLite against all 40 events. It matched 22 and excluded all 18 expected job calls. |
| 3. Secrets | Drafted policies, manifests, rotation steps and delivery checks. | Reviewed permissions against the source files, validated Terraform and ran eight delivery tests. |
| 4. Quote service | Helped triage findings and prepare the patch. | Compared Gitleaks, Bandit and pip-audit results with the code. Applied the patch to a clean copy and ran six tests. |
| 5. Platform | Organized the risks and phased plan. | Compared priorities with the findings from Parts 1–4 and the staffing, budget and audit deadlines. |

## A correction that changed the findings

The first draft classified all 36 skipped API searches as SQL probes. It grouped by source and path, and every user agent contained a JNDI marker. Decoding the search parameter separately changed the counts. The requests contained **18 SQL attempts, 11 traversal probes and 7 JNDI probes**. The [corrected query](part1-cloudflare/FINDINGS.md#evidence-queries) separates the two fields.

## Evidence and privacy

Playwright captured local summary tables generated from the exercise records and redacted scan results. I used offline secret checks and text recognition to review the submission and screenshots. Gitleaks alone missed a payment value in the supplied material, so the [delivery guard](part3-secrets/ci/guard.py) also checks for literal payment keys.
