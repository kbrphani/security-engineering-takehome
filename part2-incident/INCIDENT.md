# Export incident, 9 July 2026

**Four daily user exports left the account through unauthorized reads.** CloudTrail records 193,362,450 bytes sent. Whoever used the leaked key also created a second key and used it on the next two days. Contain the entire identity now. The evidence ends at 06:00 UTC with both keys still in scope.

## Timeline in UTC

| When | Evidence and outcome |
|---|---|
| 4–9 July, 02:00–02:07 each day | `192.0.2.200` used the Go SDK in eu-west-1. Six report listings and 12 writes succeeded. Source, cadence and destinations match the documented job. |
| 7 July 09:12 | The key was pushed to a public repository. GitHub alerted an unmonitored mailbox. The publication and alert come from `CONTEXT.md:5–6`. |
| 09:19:44–09:22:22 | `198.51.100.23` used the AWS CLI. Identity check, self lookup, key listing and bucket listing succeeded. User and attached-policy listings failed. Region discovery and GPU launch requests in us-east-1 and eu-west-1 failed. |
| 09:23:34–09:26:25 | The same IP listed both prefixes, downloaded the 6 and 7 July user snapshots, and created another key at 09:25:24. Attaching AdministratorAccess, creating a user and changing the bucket policy all failed. |
| 09:35:02 | `203.0.113.99` used Boto3 with the original key for a successful identity check. Attribution to the same person is uncertain. |
| 8 July 03:10:05–03:10:34 and 9 July 03:12:41 | `203.0.113.201` used Boto3 with the new key. The identity check, prefix listing and downloads of the 8 and 9 July snapshots succeeded. |

## Evidence and impact

Each case links to three checks against the original material. Key A is the original. Key B was created during the incident.

| Description | Location | Impact | Recommendation | PoC steps |
|---|---|---|---|---|
| [I01](evidence/README.md#i01) AWS access key published and alert missed | Original `leaked-commit.diff:15–16` and `CONTEXT.md:5–12` | The first outside call occurred 7m 44s after publication. Discovery followed publication by 44h 48m. | Replace the static key with a workload role. Page a named responder on secret alerts. | The diff shows the access key ID and redacts the secret. Match the ID locally to the initial CloudTrail events. Subtract publication time from the timestamp on CloudTrail line 13. |
| [I02](evidence/README.md#i02) Second key created | `CONTEXT.md:25–27` and `cloudtrail.jsonl:26,34–36,40` | Disabling just the original leaves a second route to the data. | Disable both keys and remove self-service key administration. | Compare `responseElements.accessKey.accessKeyId` on line 26 with `userIdentity.accessKeyId` on the later four calls. All four match. |
| [I03](evidence/README.md#i03) Unauthorized personal data reads | `CONTEXT.md:11,20–24` and CloudTrail lines 23, 24, 36, 40 | Each snapshot contains names, emails, countries and subscription status. The unique person count is unknown. | Involve Privacy now. Deduplicate affected accounts using a restricted copy. Limit the job to its required prefixes. | Select successful `GetObject` events and total `additionalEventData.bytesTransferredOut`. Check object dates, source and key against the timeline. |

![Redacted local replay of successful object reads, with bytes and key labels](evidence/reads.png)

**Detection replay.** Run the following from this part’s directory, pointing `:log` at the original export. The SQLite CLI needs JSON and `readfile` support. The output omits credential identifiers.

```sh
sqlite3 -cmd '.parameter init' -cmd '.parameter set :log /path/to/cloudtrail.jsonl' < detection.sql
```

The [query](detection.sql) matched **22 of 40 events**. Fourteen succeeded and eight were denied. It missed none of the three outside sources and matched none of the 18 expected job calls. The first match precedes the first download by 4m 22s, before any log delivery delay. This rule would miss ordinary reads from the expected NAT. The exporter’s normal activity provides a second signal for investigation.

The only observed `PutObject` calls came from the job NAT. The IAM key creation was an unauthorized change. Check both buckets’ versions, checksums and delivery records for tampering. Search account-wide trails for sessions, policy edits and subsequent use beyond the supplied window.

## Containment and recovery

1. Page the incident lead, exporter owner and Privacy. Preserve the alert, commit metadata, CloudTrail, object versions, IAM state and key IDs in restricted storage. Confirm the job schedule and whether an export is in progress. The latest two writes succeeded by 02:07:29. Confirm recipient delivery separately.
2. **Cut access immediately.** From a clean administrator session confirm the account and principal, list every key and place an explicit deny on `svc-report-export`. Deactivate all its keys, including the new one. Recheck status, investigate temporary sessions and contain any derived access. Keep the deny in force through that investigation.
3. In parallel, prepare an instance profile assuming the VM is EC2. Allow listing only the reports prefix and writing only the two required output prefixes. Require IMDSv2, remove static overrides and run a controlled canary. Verify role identity, both outputs and receipt before the next 02:00 run. If delayed, queue a rerun and have Finance and Customer Success coordinate the two contractual exports.
4. **Delete the keys** after preserving metadata, verifying inactivity and the replacement job, and reconciling other consumers. Retire the user after the session investigation. Clean the repository history and VM copies. Test the new alert route with a benign exercise.
5. Privacy and Legal start the assessment at discovery. Confirm when awareness began, controller or processor duties, customer contracts, relevant EU and UK authorities and risk to individuals. If awareness began on 9 July at 06:00 UTC, the 72-hour point is 12 July at 06:00 UTC. Document decisions and make required initial notifications without waiting for a final count. [EU GDPR Articles 33–34](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX%3A32016R0679) and [ICO guidance](https://ico.org.uk/for-organisations/report-a-breach/personal-data-breach/personal-data-breaches-a-guide/)

## Manager update at discovery

A cloud key was published on 7 July and someone used it to download four daily files of account details.
<br>We confirmed the downloads and found a second key created during the incident. Both keys need to be disabled now.
<br>The overnight job wrote both files. We still need to confirm delivery and arrange secure access for the next run.
<br>The number of people affected and whether any reports changed are still under review.
<br>Please involve Privacy, Legal, Finance and Customer Success now.
