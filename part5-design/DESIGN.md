# Six months to the observation period

Spend the first two months closing routes that already caused data loss or bypass the edge. Use the existing cloud, identity and compliance services, with $40k a year as a ceiling. As a planning estimate, reserve roughly $18k for log ingestion and retention, $12k for backup and independent security testing, and $10k for unexpected usage and follow-up. Review actual spend monthly before buying another platform.

```text
[Staff trust boundary]
Google Workspace SSO + hardware-key MFA -> AWS IAM Identity Center / Argo / GitHub / Access
Two monitored emergency identities -> dual custody -> quarterly recovery drill

[Source and build]                      [Delivery boundary]
Protected GitHub -> CI tests, scans, provenance -> OIDC -> immutable ECR
Reviewed digest promotion -------------------------------> Argo CD -> EKS

[Public edge]                           [Private AWS workloads and data]
Customers -> Cloudflare WAF -> Tunnel -> private ingress -> EKS -> private RDS/S3
Staff -> Access + MFA -> admin tunnel -> admin app with scoped privileges
KMS -> Secrets Manager -> namespaced ESO -> pods
Scoped workload roles for AWS, KMS encryption at rest, validated TLS in transit

[Separate logging and evidence account]
Cloudflare, GitHub, Argo, EKS audit, CloudTrail and RDS -> central immutable archive
                                        -> detections -> named on-call + incident record
                                        -> compliance platform -> control owner and evidence
```

## Risks in order

1. **Exposed privileged identities.** In [Part 2](../part2-incident/INCIDENT.md) a static key read multiple user exports and created a second key. Replace job keys with instance or workload roles, remove self-managed keys, bind CI OIDC claims precisely, and alert on unexpected principals, locations and export reads.
2. **Public origins and compromised blog.** [Part 1](../part1-cloudflare/FINDINGS.md) records response notes describing command output and secret markers from WordPress. Rebuild the host, isolate its network, move all public paths behind private tunnel origins and enforce SSO/MFA for admin. Restrict upload execution and outbound paths.
3. **Untrusted delivery code with production authority.** [Part 4](../part4-vulnscan/SCAN.md) requests an admin role for PRs if trust permits. Remove cloud privileges from PRs, lock publishing to reviewed main, require immutable scanned images and restrict Argo destinations and resources.
4. **Search injection and possible account takeover.** Part 1 shows database errors and suspicious login successes. Parameterize inputs, revoke affected sessions, add account-level abuse controls and measure edge false positives on mobile and school traffic.
5. **Uncontrolled secret copies and outage risk.** [Part 3](../part3-secrets/FINDINGS.md) documents chat handoffs and a value in Git and a fixed-credential process. Move production values into scoped Secrets Manager paths and verify alternating rotation, fresh-auth readiness and rollbacks before retiring old access.

## Delivery and audit evidence

I build the items marked “Me” and “With platform”. Platform reviews the latter. Each hand-off names the owner. The evidence column lists what each control should produce.

| When | Owner and work | Evidence |
|---|---|---|
| Months 0–2 | **Me:** Own the two incidents, key inventory, alert routing and a first incident drill. Build account-level high-signal detections and lock down privileged GitHub workflows. **With platform:** Ship private tunnel pilot, Access for admin, break-glass and export job role. **Hand-off to app owners:** Fix unsafe queries and account abuse before release because they own the product flows. | Time-stamped incident decisions, coverage inventory, synthetic checks, notifications, IAM changes and a record of emergency access exercise. |
| Months 2–4 | **With platform:** Migrate Orders secrets and rotate, put GitOps projects under review and pilot immutable digest promotion. Centralize logs with restricted retention and cross-account write paths. Review service metrics and verify abuse controls. | Rotation and rollback records, denied access tests, image promotion history, log delivery and alert tests, abuse controls and mobile success baselines. |
| Months 4–6 | **Me:** Rehearse SOC 2 evidence retrieval and incident response, run access review and map controls to the ISO scope and statement of applicability. **With platform:** Exercise backups, restoration and service recovery. **Hand-off to privacy/legal and governance:** Review retention and notification decisions because they own contractual obligations. | Access review sign-offs, restoration timing and data-loss results, exceptions and treatment owners, crosswalk to controls, evidence completeness and executive review record. |

After the observation period starts, keep collecting evidence and address control exceptions as they occur. Use months 6–12 to close ISO gaps, complete internal audit and management review, and prepare certification. Defer a first-party SIEM or Vault migration unless measurements show the managed services are inadequate. Operating either would compete with reliability and evidence collection.

### My first 30 days

- Write the export abuse alert and verify it against the supplied 40 events.
- Remove cloud privileges from PR testing and migrate the export job to a scoped role.
- Ship the admin Access pilot with rollback and a dashboard for direct-origin traffic, login errors and missing audit logs.

### Developer friction

Developer friction comes from protected promotion and access to secrets. Make promotion a one-click PR with the immutable digest and scanner result already attached, with a clear reviewer rotation. Provide a reusable secret template and a pre-approved writer flow so developers can wire a new reference without a ticket or access to production values.
