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

The bootstrap image tag and `/readyz` contract in this example need a verified service build before cutover. The shared OIDC providers, private network, admin secret, reviewed rotation artifact and external controllers are platform inputs. The [rotation runbook](ROTATION.md) describes the staging checks.
