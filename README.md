# learnapp security review

Start with the [export incident](part2-incident/INCIDENT.md) and [WordPress evidence](part1-cloudflare/FINDINGS.md). The supplied logs show four unauthorized user-export downloads and describe a WordPress host returning command output and configuration snippets. For the upcoming quote-service release, the strongest blockers are cloud privileges on untrusted pull requests and unsafe public YAML import.

| Part | What I did |
|---|---|
| 1. Cloudflare | [Grouped the edge records](part1-cloudflare/FINDINGS.md) by source and outcome, including mobile and school false positives. Wrote Pro-plan rules, a [private-origin design](part1-cloudflare/NETWORK.md), security groups and a [cutover plan](part1-cloudflare/ROLLOUT.md). |
| 2. Incident | [Scoped the leaked identity](part2-incident/INCIDENT.md) through the second key and newest exports. Replayed the SQLite [detection](part2-incident/detection.sql) against the provided JSONL. |
| 3. Secrets | Wrote the [target design](part3-secrets/DESIGN.md), Terraform, ESO and workload manifests, [rotation runbook](part3-secrets/ROTATION.md), Argo and CI guardrails, and [review of the draft](part3-secrets/AI-REVIEW.md). |
| 4. Service | Ran history, SAST and dependency scans and [triaged their output](part4-vulnscan/SCAN.md). [The diff](part4-vulnscan/fixes.diff) removes cloud-privileged PR tests and secures import. |
| 5. Platform | [Ranked the risks](part5-design/DESIGN.md) and mapped the first six months of remediation to audit evidence and named owners. |

## Validation and limits

Use `scripts/check.sh` with Terraform 1.12.2, actionlint 1.7.7, Gitleaks 8.24.3, Python 3 and PyYAML 6.0.5. The checks workflow runs the same script. Local checks cover provider validation, Terraform formatting, strict YAML parsing, Actions linting and secret scanning. The full check script passed locally, and all six quote-service tests passed in a clean environment with the declared dependencies. The workflow has yet to run on GitHub.

Cloudflare rule matching and EKS rotation still need staging. The handoff does not include a test account, a running cluster, build context for Orders or a deployable rotation Lambda artifact. The runbooks specify the required inputs and trust boundaries. Docker image scanning and transitive dependency resolution were outside the completed quote-service checks. The scan report gives remaining release blockers. No exercise files, logs, bundle content beyond the proposed diff, or secret values are included. Review [AI usage](AI-USAGE.md) before sharing.
