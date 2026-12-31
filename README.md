# learnapp security review

**Start with the [export incident](part2-incident/INCIDENT.md).** CloudTrail shows four unauthorized downloads and a second access key created during the incident. The [containment plan](part2-incident/INCIDENT.md#containment-and-recovery) covers both keys and the production job that depends on the original one.

Two other decisions need immediate attention. Isolate the [WordPress host](part1-cloudflare/FINDINGS.md) and [hold the quote-service release](part4-vulnscan/SCAN.md#release-note) until the release blockers are resolved.

## Review by assignment part

| Part | Findings and decisions | Implementation |
| --- | --- | --- |
| 1. Cloudflare and network | [Traffic analysis](part1-cloudflare/FINDINGS.md) · [Network diagram](part1-cloudflare/NETWORK.md) · [Rollout](part1-cloudflare/ROLLOUT.md) | [WAF and rate limits](part1-cloudflare/zone.tf) · [Tunnels and access](part1-cloudflare/routes.tf) · [Origin rules](part1-cloudflare/network/alb-sg.tf) |
| 2. AWS key incident | [Timeline and impact](part2-incident/INCIDENT.md#timeline-in-utc) · [Manager update](part2-incident/INCIDENT.md#manager-update-at-discovery) | [Detection SQL](part2-incident/detection.sql) · [Replay results](part2-incident/INCIDENT.md#evidence-and-impact) |
| 3. Secrets and delivery | [Findings](part3-secrets/FINDINGS.md) · [Design](part3-secrets/DESIGN.md) · [Rotation](part3-secrets/ROTATION.md) · [Migration](part3-secrets/PLAN.md) · [Developer guide](part3-secrets/DEV-GUIDE.md) · [AI design review](part3-secrets/AI-REVIEW.md) | [Terraform](part3-secrets/terraform) · [Kubernetes](part3-secrets/k8s) · [Argo CD](part3-secrets/argocd) · [CI](part3-secrets/ci) |
| 4. Quote service | [Scan and triage](part4-vulnscan/SCAN.md) · [Release criteria](part4-vulnscan/SCAN.md#ci-gate) | [Patch](part4-vulnscan/fixes.diff) · [Verification](part4-vulnscan/SCAN.md#poc-and-verification) |
| 5. Platform security | [Architecture and top five risks](part5-design/DESIGN.md) | [Six-month plan and ownership](part5-design/DESIGN.md#delivery-and-audit-evidence) · [First 30 days](part5-design/DESIGN.md#my-first-30-days) |

## Evidence and checks

The reports include the results. Follow a finding ID for its verification steps. The screenshots show local summaries of the exercise data. The original logs, credentials and service repository stay outside this submission.

[GitHub Actions](https://github.com/kbrphani/security-engineering-takehome/actions/workflows/check.yml) runs [the same checks](scripts/check.sh) on every push and pull request. These cover Terraform validation and test plans, YAML, workflows, delivery controls, evidence links and secret scanning across Git history and the working tree.

For a local run, use `scripts/check.sh` with Terraform 1.12.2, Python 3.12, PyYAML 6.0.5, actionlint 1.7.7 and Gitleaks 8.24.3.

## Scope and limits

The exercise supplied no live environment. Cloudflare rule matching, Argo CD migration and database rotation still need staging tests. The [rotation runbook](part3-secrets/ROTATION.md) lists the checks before retiring a credential.

The quote-service audit covered direct dependency pins. I left out image scanning because the Docker daemon was unavailable. Transitive dependencies still need review before release.

[AI assistance and verification](AI-USAGE.md) · [Checks workflow](.github/workflows/check.yml)
