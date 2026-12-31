# Delivery path

1. A developer opens a PR. The secret history check and image vulnerability scan are required checks and run without AWS credentials.
2. Protected main requires code-owner review, including for workflow edits. The merged commit rebuilds and scans an image. A scan failure stops publishing.
3. A protected publishing environment gives one exact GitHub OIDC identity temporary ECR push access for the scanned artifact.
4. A release PR promotes the immutable digest into staging. Argo syncs it, and the team checks database readiness and service smoke tests.
5. Release owners review the same digest for production, and a release manager syncs it. A bad deploy is rolled back to an approved digest.

Install `deploy.yml` under `.github/workflows/` in the GitOps repository. The starter has no Orders build source. Wire `IMAGE_CONTEXT` to the service's protected build context, or move the build workflow and update Terraform's GitHub subject together. Set the approved scanner image digests in repository variables, require protected main and independent reviewers on `orders-image-publish`, and turn on immutable ECR tags. No stored AWS keys are needed. Pin production workload manifests to the resulting digest and enforce the approved registry and provenance at admission.
