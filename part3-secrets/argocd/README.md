# Argo CD bootstrap

Target Argo CD 3.6 with separate rollback permission and revision-override enforcement. Merge `server.rbac.rollback.enforce.enable: "true"` and `application.sync.requireOverridePrivilegeForRevisionSync: "true"` in the platform-owned `argocd-cm`. Set the default authenticated RBAC role to a baseline with no application privileges and map the two named SSO groups with verified group claims. Check permissions with can-i as a developer and release manager for both apps. Avoid any wildcard binding inherited from the shared project. [Argo CD rollback and revision authorization](https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/rbac/)

![Local summary of application permissions declared in the project](../evidence/project.png)

Render the [digest-pinned workload](../DESIGN.md#verify-a-promotion) into each GitOps path with a separate namespace, secret, database and AWS reader. Platform bootstraps identities, ESO stores, Reloader and namespace policy separately. Orders app sync uses a restricted destination identity. Protect both the Application objects and repo structure from edits by app contributors. The AppProject allowlists destinations and resource kinds. Require platform admission to enforce approved digest, workload identity, namespace and secret reference, including on controller sync.

Use manual sync in both apps. The two groups may sync and roll back staging. Release managers own both operations in production. A durable rollback is a reviewed Git revert to the previous approved digest, then a sync. Test emergency history rollback on the chosen Argo version, including the separate rollback permission. Keep production history entries limited to reviewed revisions.
