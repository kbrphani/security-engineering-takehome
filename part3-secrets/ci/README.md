1. PRs run the history secret scan and container scan without AWS credentials. A leak or High/Critical image finding stops the build.
2. Code owners review changes to protected main. The merge rebuilds and rescans the image before uploading that exact artifact.
3. A main-only publishing environment with independent approval grants a short OIDC session to push to the Orders ECR repository.
4. A release PR records the published digest in staging. An Orders developer syncs it and checks database readiness and smoke tests.
5. A release manager reviews the same digest for production and syncs it, reverting to a previously approved digest on failure.
