# AWS export incident — evidence

The findings include the results. These optional steps refer to the original exercise files and local checks. Source captures stay private.

## I01

**The team missed an alert about a leaked AWS key**

1. Read CONTEXT.md lines 5–6. Compare the published fields on diff lines 15–16. The exercise hides the secret half.
2. Match the visible key ID locally to userIdentity.accessKeyId on CloudTrail lines 12 and 13. Label that ID A.
3. Compare the expected job address on line 12 with the outside call at 09:19:44 on line 13. Subtract the publication time.

## I02

**The exposed identity created another key**

1. Read the allowed key-management actions in CONTEXT.md lines 25–27. Locate the successful CreateAccessKey on line 26 of the export.
2. Compare the access key ID in the response with the ID used for the request. Label the new ID B. Keep the actual strings private.
3. Compare B with userIdentity.accessKeyId on lines 34, 35, 36 and 40. All four match. Two are downloads.

## I03

**Four user account exports left the account**

1. Select GetObject events with no errorCode in cloudtrail.jsonl. Confirm the bucket and exported object names.
2. Read lines 23, 24, 36 and 40. Compare the file dates, source addresses and key labels. Each key was used twice.
3. Add the four bytesTransferredOut fields. Keep this separate from the number of files and the number of people.
