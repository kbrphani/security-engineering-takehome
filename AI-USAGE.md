# AI usage

AI assistant assisted with reading the handoff, aggregating Cloudflare and CloudTrail logs, drafting the findings and runbooks, and writing the defensive Terraform, manifests, workflows and service patch. Python and SQLite produced the evidence counts and alert replay. Terraform, actionlint, Gitleaks, Bandit, pip-audit and pytest checked the implementation or findings. I consulted vendor documentation and advisory records for behavior that the exercise files could not establish.

The first AI draft classified all 36 skipped API searches as SQL probes. Filtering only by source and path caused the mistake. Decoding the query field showed 18 SQL attempts, 11 traversal probes and 7 JNDI probes. All 36 had a JNDI marker in the user agent. The [revised query](part1-cloudflare/FINDINGS.md#evidence-queries) counts the two fields separately.

A second check caught an incorrect Python version claim. The installed Flask and Werkzeug pins both allow Python 3.8. The updated PyYAML pin requires 3.10 or later. The patch uses 3.12, matching the local tests.

The screenshots are browser captures of locally generated summaries. Python grouped the original exercise records, parsed configuration and read redacted scanner results. Playwright captured the tables offline. The local checks used no live cloud workloads. The first GitHub Actions run caught a missing Linux checksum for the Cloudflare provider. AI assistant used Terraform to add verified Linux checksums for the pinned Cloudflare and AWS providers and updated the validation workflow to use Node 24 actions.

A separate offline review compared the original credential values with the submission and Git history. I used detect-secrets with network verification disabled and local macOS Vision text recognition for the screenshots. The payment value in the handoff was easy to miss with Gitleaks alone.

The [review of the supplied AI design](part3-secrets/AI-REVIEW.md) records additional errors in the exercise draft, including its IRSA trust condition and the rotation plan's failure to preserve existing pod credentials.

AI assistant helped revise the tunnel routes, payment checks, image promotion and rotation instructions. The first workflow relied on the scanner that missed the payment value. I checked the new guard against the original file and synthetic references. Mock plans also caught an invalid Terraform function in the first test. I kept the source-capture draft private and carried its numbered checks into this branch from the last commit before those captures. Earlier commits are intact.

A mock plan missed a DNS replacement. I reproduced it with the pinned provider and synthetic state. AI assistant helped split the requested address conversion from verified readback and add rollback tests. A second Git test exposed a scaling failure when staging was ahead. I also compared the old and proposed Argo identities and kept the original production owner.
