# AI usage

AI assistant assisted with reading the handoff, aggregating Cloudflare and CloudTrail logs, drafting the findings and runbooks, and writing the defensive Terraform, manifests, workflows and service patch. Python and SQLite produced the evidence counts and alert replay. Terraform, actionlint, Gitleaks, Bandit, pip-audit and pytest checked the implementation or findings. I consulted vendor documentation and advisory records for behavior that the exercise files could not establish.

During drafting, the first ExternalSecret manifest had duplicate `spec.target` keys. A permissive YAML parser can silently accept that and retain only the final mapping. Inspecting the draft caught it before delivery. I combined its target settings into one mapping and added duplicate-key rejection to the check script. I also ran separate dependency audit inputs after observing that the dev run did not report runtime pins.

The [review of the supplied AI design](part3-secrets/AI-REVIEW.md) records additional errors in the exercise draft, including its IRSA trust condition and the rotation plan's failure to preserve existing pod credentials.
