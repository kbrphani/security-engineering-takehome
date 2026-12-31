1. PRs run Gitleaks and reject literal payment keys in values and rendered workloads. PR jobs have no AWS role.
2. Orders code changes build an image. Trivy blocks High or Critical findings. Main rebuilds and scans the exact artifact for release.
3. An approved main job uses OIDC to publish to Orders ECR and checks the registry digest. Manifest-only changes skip publishing.
4. A reviewed PR pins that digest in staging. An Orders developer syncs it and verifies new database connections and smoke tests.
5. A new production image must match the prior staging digest. Scaling can keep the existing production image. Release managers review and sync it, reverting to an approved digest if needed.
