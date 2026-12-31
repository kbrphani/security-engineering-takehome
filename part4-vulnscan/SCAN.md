# Quote-service security review

**Hold the release.** The original CI runs untrusted PR code after assuming an AWS role with full account permissions. The public import endpoint passes untrusted YAML to a loader affected by a known code execution vulnerability. The patch closes both code paths. The historical key, remaining blockers and existing cloud state still require action before release.

## Scans and evidence

I ran these against the original `main` from the clone. Paths below are relative to the clone, with scanner tools in its sibling folders. Reports stayed in scratch storage. The dependency audit checked direct pins and did not scan a built image or resolved transitive dependencies. The Docker client was 29.6.1, but its daemon socket was inaccessible.

```sh
../bin/gitleaks git --redact --no-banner --log-opts=main --report-format=json --report-path=../quote-gitleaks.json .
# Version 8.24.3

../scanners/bin/bandit -r app.py config.py -f json -o ../bandit.json
# Version 1.9.4, run before switching to the fix branch

git show main:requirements.txt > ../requirements-runtime-main.txt
PIP_CACHE_DIR="$PWD/../pip-cache" ../scanners/bin/pip-audit --no-deps --disable-pip -r requirements-dev.txt -f json -o ../pip-audit.json
PIP_CACHE_DIR="$PWD/../pip-cache" ../scanners/bin/pip-audit --no-deps --disable-pip -r ../requirements-runtime-main.txt -f json -o ../pip-audit-runtime.json
# pip-audit 2.10.1. The dev invocation reported only the two dev pins, so I ran the runtime file separately.
```

I also reviewed the Dockerfile, Terraform and workflow by hand. Duplicate scanner records for the same advisory are merged below. Locations in the table are from `main`.

| Finding | Where | Tool(s) | True or false positive | Severity here | Why |
|---|---|---|---|---|---|
| PR code runs with an unrestricted cloud role | `.github/workflows/ci.yml:3–21`; `infra/main.tf:97–131` | Review | True | Critical | The workflow checks out PR head and runs it with OIDC-derived credentials. The role accepts a broad repo subject and allows all actions on all resources. [GitHub Security Lab](https://securitylab.github.com/resources/github-actions-preventing-pwn-requests/) |
| Unsafe YAML deserialization | `app.py:84–87`; `requirements.txt:4` | Bandit B506, pip-audit PYSEC-2021-142 | True | Critical | Public input reaches PyYAML 5.3.1 FullLoader and its known code execution path. [CVE-2020-14343](https://nvd.nist.gov/vuln/detail/cve-2020-14343) |
| Historical AWS credential pair | `9452476:config.py:2–3` | Gitleaks AWS and generic key rules, detect-secrets | True | High | Key-shaped material is paired with application configuration. A subsequent delete commit leaves it in history. The exercise values are fictional. For a real counterpart, obtain owner, policy and last-use details without trying the credential. |
| Import lacks authentication and resource limits | `app.py:84–98` | Review | True | High | An unauthenticated request can write production content, and unbounded import work can consume memory or fill the database. The patch addresses both at the import boundary. |
| SQL injection in public search | `app.py:76–81` | Bandit B608, review | True | High | A request parameter directly builds SQLite SQL. The route reads from a table serving public quotes. The extent of any other accessible data is unverified. Still block release until it is parameterized and validated. |
| Docker image can contain credentials and repository history | `Dockerfile:6–7`; no `.dockerignore` | Review | True | High | A local env file enters the image explicitly, and the broad copy can add Git metadata. Remove the copies, minimize the build context, and inspect existing images before exposing the registry. |
| Public export object policy | `infra/main.tf:28–44` | Review | True | High | Any principal can read objects if the policy is effective. S3 Block Public Access could prevent policy application or access. Check it and make the bucket policy private before export. |
| Postgres open to the Internet and attached to app VM | `infra/main.tf:48–73` | Review | True | Medium | The security group allows 5432 from all IPv4 addresses. The current service uses SQLite and no listening Postgres is shown. Create a dedicated DB group that trusts only the app group before DB rollout. |
| IMDSv1 allowed | `infra/main.tf:75–78` | Review | True | Medium | Metadata is reachable without the IMDSv2 token. No instance profile or metadata exposure path is shown here. Require IMDSv2 before adding an instance role. |
| Unencrypted-volume default unspecified | `infra/main.tf:80–82` | Review | True, conditional | Medium | Volume encryption depends on account defaults and AMI settings. Require encryption explicitly and verify the launch configuration. |
| End-of-life Python base | `Dockerfile:1,5` | Review, package metadata | True | High | Python 3.8 is end-of-life. The original Flask and Werkzeug pins both declare Python 3.8 support. The patched PyYAML pin requires Python 3.10 or later, so the patch moves the image to Python 3.12. Pin its approved digest and scan the built image before release. [Python release status](https://devguide.python.org/versions/) |
| Flask `Vary: Cookie` advisory | `requirements.txt:1` | pip-audit PYSEC-2026-2151 | True, low reachability | Low | The repo has no Flask session access. Upgrade before introducing session-dependent cached responses. |
| Werkzeug Windows path advisories | `requirements.txt:2` | pip-audit PYSEC-2026-2044, 2046, 2320, 4312 | True, low reachability | Low | Dependency versions are affected. The supplied deploy uses Linux and has no user-controlled file-serving route. Upgrade with Flask. |
| Paramiko server, key-file and signature advisories | `requirements.txt:5` | pip-audit PYSEC-2018-19, PYSEC-2018-69, PYSEC-2022-166, PYSEC-2026-2858 | True, low reachability | Low | I found no SSH listener or Paramiko import in the supplied service. Remove the dependency if the export job also has no caller. |
| Requests redirect, TLS, netrc and zip advisories | `requirements-dev.txt:3` | pip-audit PYSEC-2018-28, PYSEC-2023-74, PYSEC-2026-1872, 1873, 2275 | True, low reachability | Low | It is a dev-only pin with no caller in the supplied tests. Remove it if unused or upgrade it. Keep credentials out of the test runner. |
| pytest shared temp-directory advisory | `requirements-dev.txt:2` | pip-audit PYSEC-2026-1845 | True, low reachability | Low | A shared Unix runner is the relevant exposure. The workflow uses a fresh hosted runner. Upgrade the dev pin. |
| Test fixture resembles an AWS credential | `5f7f06f:tests/fixtures/fake_credentials.json:2–3`; `tests/test_app.py:31–34` | Gitleaks, detect-secrets | False positive | Low | The test reads the JSON shape and never uses the value for authentication. Scope any exception to this exact fixture fingerprint. |
| MD5 for cache key | `app.py:48–50` | Bandit B324 | False positive | Low | The only caller uses a constant key for an in-memory response cache. No credential, integrity or trust decision depends on the hash. |
| Fixed process invocation | `app.py:5,58–63` | Bandit B404, B603, B607 | False positive for request injection | Low | Fixed arguments, no shell and no request data. Use a build-provided version string if the container should ship without Git. |
| Bind to all interfaces | `app.py:101–103` | Bandit B104 | False positive in deployment context | Low | The image starts Gunicorn. Binding the container interface is required for ingress. Control exposure with network policy. |

## Fixes

The cloud role ranked first because its blast radius spans the account. The YAML import ranked second because it let public input reach an affected deserializer and gave anonymous users a write path. The historical credential needs incident containment before any Git cleanup. Search injection and the packaging and storage issues remain release blockers.

`fixes.diff` is `git diff main..fix/production-security`. It moves unit tests to ordinary unprivileged PR jobs, removes the unused AWS CI role and policy, and secures import with a bounded authenticated request, safe parsing and validated records. The image uses Python 3.12 to support the updated parser. Provision the import token through a managed secret at deploy time and give it only to the import caller. Without a configured token the route denies access. Limit the route to the service's operator path at ingress.

I installed the patched `requirements-dev.txt` in a clean Python 3.12.11 environment and ran `../quote-test/bin/python -m pytest -q`. All six tests passed with the declared pins, including authenticated import, wrong or missing credentials, and rejecting invalid and oversized records. I also checked Terraform formatting, linted the workflow, applied the submitted diff to a clean archive of `main`, and reran all six tests. The installed package metadata confirms every runtime pin allows Python 3.12. The hosted workflow and cloud IAM state still need an environment check.

If this workflow or key was ever active, disable the privileged workflow and role trust first, revoke active sessions, rotate the historical key, then review CloudTrail and GitHub run activity. Assess and contain any issued credentials and touched resources before deleting the old role or cleaning Git history.

## Release note

1. Block release until the CI role is revoked where deployed and the historical export key is confirmed invalid.
2. Block release until the import patch is deployed behind operator access and search uses parameters.
3. Block release until the rebuilt image uses a supported base, excludes env/Git data, and passes an image scan, and S3 exports are private.
4. By 6 Jan 2027, require IMDSv2 and volume encryption and restrict the Postgres group before attaching a database.
5. By 13 Jan 2027, remove unused Paramiko and Requests and update the remaining low-reachability dependency pins.

## CI gate

Run an exact secret scan, high-confidence SAST and IaC/workflow policy checks on each PR. Block new credentials, high-confidence High/Critical code findings and explicit hazards such as public data buckets and privileged PR execution. Audit the resolved lockfile and block production High/Critical vulnerabilities with available fixes. Flag any required exception for release approval. Scan the exact built digest before publishing. Run a full history and dependency/image rescan weekly and open owned tickets for newly disclosed findings. A suppression names the exact fingerprint or rule and line, gives verified context and an expiry, and needs review from security and the owning service team. No blanket path exceptions.
