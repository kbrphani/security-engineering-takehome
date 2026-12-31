# Add a new secret in 3 steps

1. **Open a service PR.** Give the secret a purpose, owner, rotation schedule and separate staging and production paths. Follow [the Orders example](k8s/identity.yaml) for the field mapping and [the Deployment template](k8s/workload.yaml.in) for the reference. For another secret, give it a dedicated target and have the platform code owner review the exact IAM grant. Include field names only.
2. **Have the issuer set the value.** For generated credentials, use the approved provisioning job. For a vendor key, its owner writes directly to the approved Secrets Manager path through a scoped writer role. The PR records the path and provisioning status. Keep production values out of chat, Git and build logs.
3. **Check delivery before promotion.** Confirm the staging ExternalSecret reports Ready and the new pods can open a fresh connection. Promote the reviewed image digest through the production PR. If a check fails, share the secret name, namespace and failed condition with the on-call owner.

The target is same-day delivery through routine code review. The issuer and platform-owned identity changes must be available before onboarding a service.
