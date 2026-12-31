# Review of the supplied AI draft

I would hold the merge. The first two issues independently prevent this from being a safe starting point.

| File and line | What breaks | What to change |
|---|---|---|
| `terraform/main.tf:43–48` | IRSA verifies the EKS issuer and audience but trusts any subject from that issuer. | Match the exact namespaced reader service account in `sub` and keep the `aud` check. |
| `terraform/main.tf:63–70` | Production wildcard permits reading other paths where key policies allow it. The reader's decrypt is unconstrained on the Orders key. | Limit Secrets Manager to the one secret ARN, and KMS to that key, the regional Secrets Manager service, and the matching SecretARN encryption context. |
| `terraform/main.tf:35–58`; `k8s/external-secrets.yaml:12–15` | Terraform declares a role but creates no binding for the service account used by ESO. The example can fail authentication or depend on a shared controller identity. | Add a dedicated annotated account in Orders and reference it from the namespace's store. Restrict token requests to ESO. |
| `k8s/external-secrets.yaml:2–15,23–26` | A shared ClusterSecretStore can let other namespaces request a secret through this identity. | Use a namespaced SecretStore with an exact reader scope. Match the installed CRD API version. |
| `terraform/main.tf:29–32`; `ROTATION.md:3` | The draft creates metadata only. There is no seed process, Lambda, isolated rotation execution role, permission, or schedule in Terraform. | Document managed bootstrap separately and provision a scheduled, pinned PostgreSQL multi-user rotation function and private connectivity. |
| `terraform/main.tf:77–81,93–99` | The wildcard GitHub subject allows contexts beyond the intended release path. An account-level provider may already exist. | Reference the existing provider and use the exact environment subject with a main-only protection rule, controlled reviewers and a matching workflow. |
| `k8s/external-secrets.yaml:27–34`; current `apps/orders-api/deployment.yaml:21–27` | The target name does not match the current Deployment. Only the password syncs, and the username is hardcoded. | Update Deployment and ESO together to use a new Secret and atomically project username and password. |
| `ROTATION.md:3–6` | Single-user rotation breaks new connections until rollout finishes. One hour of ESO lag makes the window worse. Old pool health can conceal the outage. The draft doesn't ship the rollout config it relies on. | Use alternating users, one-minute ESO sync, scoped reload, a surge rollout and fresh-auth readiness. Test capacity and verify old consumers drain. |
| `ROTATION.md:5`; current `argocd/application-orders-api.yaml:15–16` | Auto-reload is broad, and Argo self-heal can interfere with a rollout mutation. | Watch the exact Secret and ignore only the Reloader annotation in the matching Deployment. |
| `ROTATION.md:7` | Restoring a stage cannot restore a password in Postgres. Rollback to an invalid login compounds the outage. | Confirm the previous credential in a fresh connection and then restore its version. Repair DB and secret together if the previous password has already changed. |

These are reasonable in context: KMS key-policy `Resource = "*"` refers to the attached key, and the account root principal enables IAM delegation without giving all identities decrypt access. Keep that delegation reviewed. ECR's authorization action needs `Resource = "*"`, while image push actions are repository-scoped. ESO `creationPolicy: Owner` is appropriate for a new, dedicated Secret with deletion protection in the rollout plan.

Require a human owner to trace each identity and each failure path against the vendor docs and run a staging rotation and rollback before an AI-drafted security change enters review.
