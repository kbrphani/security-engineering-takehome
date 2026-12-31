# Orders secret flow

```text
Today: engineer chat + laptop -> hand-written K8s Secret -> orders-api
       GitHub PR/deploy job -> static IAM user -> broad AWS access

Target
[GitHub] Protected main + publishing environment
    -> OIDC (exact aud/sub) -> [AWS] ECR push role -> orders-api ECR only
    -> reviewed digest promotion -> [Argo CD] orders project -> [EKS] orders
[AWS] KMS -> Secrets Manager orders DB credential (username + password)
                    ^                            |
                    |                            v
    rotation Lambda + separate DB admin secret   ESO on EKS (IRSA, orders-db-reader)
                    |                            |
                    v                            v
             [RDS] two login roles          namespaced K8s Secret
                                                 |
                                                 v
                                      orders-api starts with env values
```

ESO exchanges a token for the dedicated reader service account. The app pod uses a different account with no AWS secret permission and receives username/password through the resulting Kubernetes Secret. The design gives neither developers nor CI read access to the value. Restrict ESO, Reloader, admission, access to Secrets, pod exec and service-account token requests in production. An actor who can deploy arbitrary workloads in that namespace may be able to get the value even without direct Secret read RBAC. Review workload changes, enforce image provenance at admission, and keep ESO stores and service accounts platform-owned.

One managed store and a namespaced integration suit a three-person team. Secrets Manager handles versions, access logs and rotation scheduling. ESO keeps the current env-based app interface. Vault adds a service to maintain. SOPS with KMS keeps encrypted values in Git but still needs a separate rotation mechanism. Enable EKS secret encryption and audit Secret access. Scope KMS identity grants, secret grants and namespaces separately for each environment. [External Secrets AWS authentication](https://external-secrets.io/latest/provider/aws-access/) · [Secrets Manager KMS policy behavior](https://docs.aws.amazon.com/secretsmanager/latest/userguide/security-encryption.html)

## Deployment prerequisites

The 2023 GitOps repository is assumed to retain its original OIDC subject format (`CONTEXT.md:13`). Match the exact protected environment in Terraform, require independent review and limit the environment to main. Check the repository’s subject settings before use. A rename, transfer or move to immutable subjects can require an exact owner and repository ID in the trust policy. Never widen the subject to make a failed release pass. [GitHub OIDC subjects](https://docs.github.com/en/actions/reference/security/oidc)

Install [deploy.yml](ci/deploy.yml) in the GitOps repository’s workflow directory. Supply the actual protected Orders build context at `IMAGE_CONTEXT` and approved digest-pinned scanner references in `TRIVY_IMAGE` and `GITLEAKS_IMAGE`. Require code-owner checks and immutable ECR tags. A reviewed digest promotion connects publishing to [manual Argo sync](argocd/README.md). The pipeline has no permission to read production secrets or change the cluster.

Verify the service build implements fresh database authentication at `/readyz` before cutover. The shared OIDC providers, private network, admin secret, reviewed rotation artifact and external controllers are platform inputs. The [rotation runbook](ROTATION.md) describes the staging checks.

## Verify a promotion

Keep [guard.py](ci/guard.py) under `ci/` and the [workload template](k8s/workload.yaml.in) under `k8s/` in GitOps. Require reviews for the workflow, guard, chart, template and release paths. The workflow expects Helm, an existing Payments chart in `apps/payments` and both Orders environment files. Bootstrap them from a verified release before enabling this gate. The sample provides only Payments values. Require `env.PSP_LIVE_KEY.valueFrom.secretKeyRef` with a name and key. Render the equivalent Kubernetes environment entry. A missing chart, reference or digest fails closed.

1. Compare the job summary to the approved main run. The role can [push and read back the manifest](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-push-iam.html) only in Orders ECR. The workflow checks the tag's registry digest against the push result. Use the full verified repository and digest as `REF`.
2. Run `python3 ci/guard.py render staging "$REF" k8s/workload.yaml.in` and commit the output to `apps/orders-api/staging/workload.yaml`. Use a separate staging namespace with its own identically named Secret and service account. ESO delivers the host from the environment’s database secret together with the credentials. Verify the staging database endpoint explicitly. Require independent release review of the digest and scan record.
3. After staging passes, render with `production` into `apps/orders-api/production/workload.yaml`. CI validates both manifests on every change. Only a new production digest must match staging at the base commit. Scaling keeps the current digest even if staging has moved ahead. Changes to pod settings still require normal review and admission checks. Keep the branch current before merge. For a durable revert, restore the approved staging digest first. Emergency rollback uses restricted Argo history. Git comparisons cannot establish that staging passed or prove image provenance. Platform admission and human approvals remain required.
