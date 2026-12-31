# Production export credential incident

**Confirmed unauthorized access to personal data.** Four successful reads transferred 193,362,450 bytes from four daily user exports. A second access key created by the intruder stayed usable after the original disclosure. Treat both keys and the entire service principal as compromised.

| UTC | What the evidence shows |
|---|---|
| 4–9 Jul, around 02:00–02:07 daily | The job's documented NAT `192.0.2.200` performed one report listing and two expected writes per day in eu-west-1. All 18 calls succeeded. Schedule, source, region and operations match the job. |
| 7 Jul 09:12 | The original credential was pushed to a public repository. The initial GitHub alert went to an unmonitored mailbox. |
| 7 Jul 09:19:44–09:22:22 | From `198.51.100.23`, the original key confirmed identity, looked up its IAM user, listed its keys and listed account buckets. Listing users and attached policies was denied. Region discovery and two GPU instance launch requests were denied. |
| 7 Jul 09:23:34–09:26:25 | Same source listed the user exports and reports prefixes and read the 6 and 7 Jul user snapshots. It created a second key at 09:25:24, using the self-service IAM policy. Policy attachment, new user creation and a bucket policy change were denied. |
| 7 Jul 09:35:02 | `203.0.113.99` successfully checked identity with the original key. It also falls outside the job's source and behavior. |
| 8 Jul 03:10:05–03:10:34 and 9 Jul 03:12:41 | `203.0.113.201` used the newly created key, confirmed identity, listed the export prefix and read the 8 and 9 Jul snapshots. |
| 9 Jul 06:00 | Discovery and end of the supplied export. No containment action is recorded in the evidence. |

The four positive `GetObject` events have `additionalEventData.bytesTransferredOut` of 48,213,077, 48,302,911, 48,391,450 and 48,455,012. Match the key ID in `CreateAccessKey.responseElements.accessKey` to the 8 and 9 July events. Each snapshot contains name, email, country and subscription status. Count unique people across snapshots from a restricted copy. The logs show no unauthorized writes in the supplied slice. The policy allowed writes to both buckets, so check object versions, checksums and delivery manifests for possible tampering. Look across all regions, trails, bucket data events and subsequent time windows for further reads, writes, keys or sessions. Avoid assuming that different IPs identify different people.

The detection replay returned 22 events. The first was the 09:19:44 identity check, 7 minutes 44 seconds after publication and before the first S3 read. The detector keys on the IAM principal and expected job network, so the second key is covered automatically.

## Containment and recovery

1. Declare the incident. Page on-call, the job owner, privacy/legal and the incident lead. Open a restricted evidence store. Record timestamps, key IDs and current IAM state, and preserve CloudTrail, S3 audit data, the commit and the GitHub alert. Start the privacy clock and impact assessment immediately.
2. In parallel, prepare an EC2 instance profile for the exporter. Allow report listing on its needed prefix and writes only to its two output prefixes. Use IMDSv2, validate the service's credential provider chain and check for customer export dependencies. No key self-management or account bucket listing.
3. **Cut access immediately** from a clean admin role. Confirm the IAM identity and list every key. Apply a principal-wide explicit deny and deactivate all keys on the compromised IAM user, including the second key. Keep the deny in force and investigate any temporary sessions and alternate principals. Do not delay containment for the night's batch. If the instance profile is not ready, pause the job, queue a rerun and have Finance and customer success coordinate delivery. The 02:00 run already completed before discovery.
4. Attach the profile, remove explicit credentials from the process, run a canary through the actual job with controlled destinations and check CloudTrail for the role identity. Verify both output files and recipient delivery before clearing the backlog. Handle job failure with the clean role or a scoped operator-mediated export.
5. **Delete keys** after preserving key metadata, confirming the deny and inactivity, checking the canary and reconciling scheduled consumers. Remove the unused IAM user and local credentials, remove the secret from repository history where practical, and keep the deny in force until session investigation is complete. Route secret-scan alerts to an owned paging path. Enable object versioning and alert on unexpected export reads or writes.
6. Privacy/legal should assess notification immediately and document the decision. If awareness begins 9 Jul at 06:00 UTC, the 72-hour point is 12 Jul at 06:00 UTC. Confirm applicable EU and UK regulators and controller/processor obligations, including customer notice terms and whether people must be notified due to high risk. Don't wait for a final affected-person count to start a required notice. [EU GDPR Articles 33–34](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX%3A32016R0679) · [ICO breach reporting guide](https://ico.org.uk/for-organisations/report-a-breach/personal-data-breach/personal-data-breaches-a-guide/)

## Manager update at discovery

A cloud credential was published on 7 July, and someone used it to download four daily files of user account data.  
We confirmed the downloads and found that the intruder created a second key. Both keys need to be disabled now.  
The overnight report ran before discovery. We’re preparing a safer way to run the next report and catch up if needed.  
We’re checking how many people were affected and whether any reports were changed.  
Please bring Privacy, Legal, Finance and Customer Success into the response now.
