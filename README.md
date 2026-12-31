# learnapp security review

Start with the [export incident](part2-incident/INCIDENT.md) and [WordPress evidence](part1-cloudflare/FINDINGS.md). In the fictional incident, CloudTrail records four unauthorized user-export downloads. The edge sample contains exercise response notes describing WordPress command output and configuration snippets. For the upcoming quote-service release, the strongest blockers are cloud privileges on untrusted pull requests and unsafe public YAML import.

| Assignment section | Evidence and deliverables |
|---|---|
| **1. Cloudflare, WAF and the network path** | [Log findings and queries](part1-cloudflare/FINDINGS.md), [WAF and rate-limit Terraform](part1-cloudflare/zone.tf), [tunnels and staff access](part1-cloudflare/routes.tf), [origin security groups](part1-cloudflare/network/alb-sg.tf), [network design](part1-cloudflare/NETWORK.md) and [cutover plan](part1-cloudflare/ROLLOUT.md). |
| **2. Leaked AWS key incident** | [UTC timeline, data exposure, containment and manager update](part2-incident/INCIDENT.md) and [the detection query](part2-incident/detection.sql) replayed against the supplied CloudTrail records. |
| **3. Secrets, rotation and delivery guardrails (Argo CD, CI)** | [Current findings](part3-secrets/FINDINGS.md), [target design](part3-secrets/DESIGN.md), [Terraform](part3-secrets/terraform), [Kubernetes manifests](part3-secrets/k8s), [rotation runbook](part3-secrets/ROTATION.md), [rollout](part3-secrets/PLAN.md), [developer guide](part3-secrets/DEV-GUIDE.md), [Argo CD](part3-secrets/argocd), [CI](part3-secrets/ci) and [AI draft review](part3-secrets/AI-REVIEW.md). |
| **4. Vulnerability scan, triage and fix** | [Scanner commands, versions, evidence, triage, release note and CI gate](part4-vulnscan/SCAN.md) and [the tested patch](part4-vulnscan/fixes.diff). A [fresh database check](part4-vulnscan/SCAN.md#fresh-database-check) caught a failure the tests missed. |
| **5. Security design for the whole platform** | [Trust boundaries, ranked risks, six-month plan, ownership and audit evidence](part5-design/DESIGN.md). |
| **Setup. Repository and automated checks** | This README, [AI usage and verification](AI-USAGE.md), [local checks](scripts/check.sh) and [GitHub Actions workflow](.github/workflows/check.yml). See validation status below. |

## Validation and limits

The 62 linked cases give optional reproduction steps. Eight screenshots show local summaries. Source excerpts stay private. I verified the 25 inputs against the original archive and replayed the detector on all 40 CloudTrail records.

Use `scripts/check.sh` with Terraform 1.12.2, actionlint 1.7.7, Gitleaks 8.24.3, Python 3 and PyYAML 6.0.5. The checks workflow runs the same script. Checks include Terraform validation and mock plans, YAML and workflow checks, evidence links, eight delivery tests, five offline DNS plans and secret scanning. The full check script passed locally, and all six quote-service tests passed in a clean environment with the declared dependencies. Open [Submission checks](https://github.com/kbrphani/security-engineering-takehome/actions/workflows/check.yml) to see the latest result for `main`.

I separately checked nine objects, including a locally rendered workload, against the Kubernetes 1.34, Argo CD 3.6 and External Secrets 1.0 schemas. Static validation cannot prove runtime authorization or failover.

DNS type changes require a reviewed same-record edit. Cloudflare matching, Argo ownership transfer and EKS rotation still need staging. The handoff does not include a test account, a running cluster, Payments chart, Orders build context or a deployable rotation Lambda artifact. The runbooks specify the required inputs and trust boundaries. Docker image scanning and transitive dependency resolution were outside the completed quote-service checks. The scan report gives remaining release blockers. The source package, raw logs, quote-service clone and credential values are excluded.
