# Secrets and deployment controls — evidence

The findings include the results. These optional steps refer to the original exercise files and local checks. Source captures stay private.

## S01

**Pull requests can run a job with broad cloud access**

1. Read the two triggers in the original deploy workflow and follow both into the deployment job.
2. Find the two credential references on lines 15–16. Check whether the job restricts that step to an approved branch or environment.
3. Read the attached policy on lines 4–5. Both the registry and secret actions use wildcards across resources.

## S02

**A payment key is stored directly in Git**

1. Open the production values file. Read the field name on line 9 without copying its value.
2. From Part 3, run `detect-secrets scan --no-verify --all-files platform-gitops`. Inspect only the location and detector name.
3. Compare the alert with the YAML. It is a literal under env. The Gitleaks package scan missed this line.

## S03

**The secret handoff leaves extra copies**

1. Read steps 2 and 3 of the original runbook. Identify where the value is first sent and which account performs the update.
2. Inspect the command template on line 10. It takes a literal value on the command line. Do not run it with a password.
3. Read line 13 and compare the note’s audience with the people who need the production value.

## S04

**Running pods keep the old database password**

1. Read the replica count on line 7 and the pool size on lines 28–29. Multiply them to get 60.
2. Compare the fixed username and the password reference on lines 21–27. Read the startup comment and the Part 3 connection notes.
3. Find the manual restart on runbook line 12. Trace what happens if the password changes before that step.

## S05

**Orders shares the default Argo CD project**

1. Find project and targetRevision in the original Application. Confirm the project is default and the revision is main.
2. Read the destination namespace and both automated sync settings.
3. Compare these fields with the proposed project and applications. Confirm which roles can change production before enabling sync.

## S06

**Orders uses the default Kubernetes account**

1. Locate the Orders namespace near the top of `deployment.yaml`.
2. Read the serviceAccountName field in the pod template. It is explicitly set to default.
3. Compare the proposed k8s/identity.yaml. Check that the application and the secret reader use distinct names and only the reader has the AWS role.

## S07

**The image is selected by a tag**

1. Open the container definition and read the full image reference on line 17.
2. Check its ending. The reference contains a colon followed by a version. It has no @sha256 digest.
3. Compare the reference with the proposed delivery process. Require the same reviewed digest in staging and production.

## S08

**Orders has no database readiness check**

1. Read the container definition through line 31. List its field names using a YAML parser.
2. Check for readinessProbe in spec.template.spec.containers[0]. The local check returns False.
3. Compare the proposed workload manifest. Confirm that the /readyz route exists in the application before deploying it.

## S09

**Nobody tracks when a secret needs to change**

1. Read the turnaround time and rotation entry at the end of the runbook.
2. Compare those entries with the inventory statement in Part 3, CONTEXT.md line 8.
3. Look for a next date and a record of completed rotations in those sources. Neither gives a scheduled date or a completed request.

## D01

**The draft trusts too many Kubernetes identities**

1. Find the trusted cluster issuer in the role for Orders.
2. Read the full condition through its closing braces. Identify the audience test and look for a subject test.
3. Compare the proposed Terraform with the draft. The corrected subject names one service account.

## D02

**The reader asks for every production secret**

1. Find the secret read actions on line 64. Follow the resource on line 65 to the wildcard.
2. Read the decrypt action and the key on lines 69–70. Check the statement for service and secret conditions.
3. Compare that scope with the one Orders secret. Do not assume all production keys would actually decrypt.

## D03

**The reader account has no role binding in the draft**

1. Read the role name in Terraform and identify the policy attached to it.
2. Read the account and namespace under serviceAccountRef in the store.
3. Search the draft manifests for an account declaration that connects the two. Compare the missing binding with k8s/identity.yaml in the proposed fix.

## D04

**A shared store can cross team boundaries**

1. Open the first object in external-secrets.yaml and note its kind and name.
2. Find the Orders namespace on the second object. Follow its store reference back to the first object.
3. Check whether the draft limits use of the shared store to Orders. Compare it with the proposed namespaced store.

## D05

**The draft creates a container for a secret but no rotation**

1. Read the Orders secret definition at lines 29–32.
2. List all resource types declared in the draft. Look for a function, an invocation permission and a rotation resource.
3. Compare the list with the promise in ROTATION.md line 3. Identify the missing setup before approving the draft.

## D06

**The draft accepts too many GitHub jobs**

1. Read the repository name on line 7. Check the audience on line 95.
2. Read the subject condition on line 98. The final wildcard does not select a particular environment.
3. Compare the pattern with the protected publishing environment in the proposed workflow. Verify the actual subject before rollout.

## D07

**The new secret does not match the running application**

1. Read the target name and fields in the draft ExternalSecret.
2. Find the username and the secret reference in the existing Orders deployment.
3. Compare the two names and the projected fields. Verify the proposed fix gives both credentials the same source.

## D08

**Changing one password can interrupt new connections**

1. Find the single-user setting and the hourly refresh in ROTATION.md.
2. Read the startup-only comment in the Orders deployment. Follow a fresh connection immediately after the database change.
3. Check whether any step keeps a valid old login for those pods. The draft gives no overlap period.

## D09

**The draft restart can conflict with Argo CD**

1. Read the automatic reload instruction on line 5 of the rotation draft.
2. Compare that instruction with selfHeal in the original Application.
3. Check the draft for a scoped exception and an actual rollout configuration. Neither is included. Confirm one clean restart in staging before rollout.

## D10

**Restoring a label may leave the wrong password in place**

1. Read how the draft changes the database password on line 3.
2. Compare that change with the recovery step on line 7. Identify which system the label change affects.
3. Look for a step that restores the database password or tests a fresh login. The draft has neither.
