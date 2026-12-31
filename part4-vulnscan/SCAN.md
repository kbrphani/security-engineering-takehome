# Quote-service security review

**Hold the release.** The original PR workflow requests a role whose inline policy allows all AWS actions. If the role assumption succeeds, it runs PR code with those credentials. The public import endpoint passes untrusted YAML to a loader affected by a known code execution vulnerability. The [patch](fixes.diff) removes AWS access from tests and changes how imports are authenticated and parsed. The historical key, remaining blockers and existing cloud state still require action before release.

## Scans and evidence

I used the supplied bundle’s `main` at `6960966`. Paths below are relative to the clone, with scanner tools in its sibling folders. Reports stayed in scratch storage. The dependency audit checked direct pins and did not scan a built image or resolved transitive dependencies. The Docker client was 29.6.1, but its daemon socket was inaccessible.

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

<details>
<summary>View local scanner summaries with credential values removed</summary>

![Source and history alerts grouped by scanner and location](evidence/checks.png)

![Unique advisory IDs by package and scope](evidence/pins.png)

</details>

I also reviewed the Dockerfile, Terraform and workflow by hand. Duplicate scanner records for the same advisory are merged below. Locations in the table are from `main` unless a historical commit is shown. Each case links to three checks against the original material.

| Finding | Where | Tool(s) | True or false positive | Severity here | Why |
|---|---|---|---|---|---|
| [Q01](evidence/README.md#q01) PR code runs with an unrestricted cloud role | `.github/workflows/ci.yml:3–21`; `infra/main.tf:97–131` | Review | True | Critical | PR head is checked out before AWS setup and test execution. Trust uses a legacy organization wildcard with no explicit audience condition. No cloud session was tested. [GitHub Security Lab](https://securitylab.github.com/resources/github-actions-preventing-pwn-requests/) |
| [Q02](evidence/README.md#q02) Unsafe YAML deserialization | `app.py:84–87`; `requirements.txt:4` | Bandit B506, pip-audit PYSEC-2021-142 | True | Critical | Public input reaches PyYAML 5.3.1 FullLoader and its known code execution path. [CVE-2020-14343](https://nvd.nist.gov/vuln/detail/cve-2020-14343) |
| [Q03](evidence/README.md#q03) Historical AWS credential pair | `9452476:config.py:2–3` | Gitleaks AWS and generic key rules | True | High | Key-shaped material is paired with application configuration. A subsequent delete commit leaves it in history. The exercise values are fictional. For a real counterpart, obtain owner, policy and last-use details without trying the credential. |
| [Q04](evidence/README.md#q04) Import lacks authentication and resource limits | `app.py:84–98` | Review | True | High | An unauthenticated request can write production content, and unbounded import work can consume memory or fill the database. The patch addresses both at the import boundary. |
| [Q05](evidence/README.md#q05) SQL injection in public search | `app.py:76–81` | Bandit B608, review | True | High | A request parameter directly builds SQLite SQL. The route reads from a table serving public quotes. The extent of any other accessible data is unverified. Still block release until it is parameterized and validated. |
| [Q06](evidence/README.md#q06) Docker image can contain credentials and repository history | `Dockerfile:6–7`; no `.dockerignore` | Review | True | High | The explicit copy fails on a clean checkout because `.env` is absent. Supplying the local file as directed in `README.md:11` bakes its contents into the image. The broad copy can add Git metadata, and `.gitignore` omits `.env`. Remove the env copy, use an explicit file list, exclude local secrets from Git and Docker, and inspect any existing images. |
| [Q07](evidence/README.md#q07) Public export object policy | `infra/main.tf:28–44` | Review | True | High | Any principal can read objects if the policy is effective. S3 Block Public Access could prevent policy application or access. Check it and make the bucket policy private before export. |
| [Q08](evidence/README.md#q08) All-IPv4 Postgres ingress on app VM | `infra/main.tf:48–73` | Review | True | Medium | The security group allows 5432 from all IPv4 addresses. The current service uses SQLite and no listening Postgres is shown. Create a dedicated DB group that trusts only the app group before DB rollout. |
| [Q09](evidence/README.md#q09) IMDSv1 allowed | `infra/main.tf:75–78` | Review | True | Medium | Metadata is reachable without the IMDSv2 token. No instance profile or metadata exposure path is shown here. Require IMDSv2 before adding an instance role. |
| [Q10](evidence/README.md#q10) Root volume encryption unspecified | `infra/main.tf:80–82` | Review | True, conditional | Medium | Volume encryption depends on account defaults and AMI settings. Require encryption explicitly and verify the launch configuration. |
| [Q11](evidence/README.md#q11) Fresh database fails while health stays green | `Dockerfile:10`, `app.py:29–45,53–55,101–103`, `tests/test_app.py:11–15` | Manual startup check | True | High | Gunicorn imports the app without running the initial schema setup. The tests create tables first. A clean deployment can receive traffic before it can serve quotes. |
| [Q12](evidence/README.md#q12) End-of-life Python base | `Dockerfile:1,5` | Review, package metadata | True | High | Python 3.8 is end-of-life. The original Flask and Werkzeug pins both declare Python 3.8 support. The patched PyYAML pin requires Python 3.10 or later, so the patch moves the image to Python 3.12. Pin its approved digest and scan the built image before release. [Python release status](https://devguide.python.org/versions/) |
| [Q13](evidence/README.md#q13) Flask `Vary: Cookie` advisory | `requirements.txt:1` | pip-audit PYSEC-2026-2151 | True, low reachability | Low | The repo has no Flask session access. Upgrade before introducing session-dependent cached responses. |
| [Q14](evidence/README.md#q14) Werkzeug Windows path advisories | `requirements.txt:2` | pip-audit PYSEC-2026-2044, 2046, 2320, 4312 | True, low reachability | Low | Dependency versions are affected. The supplied deploy uses Linux and has no user-controlled file-serving route. Upgrade with Flask. |
| [Q15](evidence/README.md#q15) Paramiko server, key-file and signature advisories | `requirements.txt:5` | pip-audit PYSEC-2018-19, PYSEC-2018-69, PYSEC-2022-166, PYSEC-2026-2858 | True, low reachability | Low | I found no SSH listener or Paramiko import in the supplied service. Remove the dependency if the export job also has no caller. |
| [Q16](evidence/README.md#q16) Requests redirect, TLS, netrc and zip advisories | `requirements-dev.txt:3` | pip-audit PYSEC-2018-28, PYSEC-2023-74, PYSEC-2026-1872, 1873, 2275 | True, low reachability | Low | It is a dev-only pin with no caller in the supplied tests. Remove it if unused or upgrade it. Keep credentials out of the test runner. |
| [Q17](evidence/README.md#q17) pytest shared temp-directory advisory | `requirements-dev.txt:2` | pip-audit PYSEC-2026-1845 | True, low reachability | Low | A shared Unix runner is the relevant exposure. The workflow uses a fresh hosted runner. Upgrade the dev pin. |
| [Q18](evidence/README.md#q18) Test fixture resembles an AWS credential | `5f7f06f:tests/fixtures/fake_credentials.json:2–3`; `tests/test_app.py:31–34` | Gitleaks | False positive | Low | The test reads the JSON shape and never uses the value for authentication. Scope any exception to this exact fixture fingerprint. |
| [Q19](evidence/README.md#q19) MD5 for cache key | `app.py:48–50` | Bandit B324 | False positive | Low | The only caller uses a constant key for an in-memory response cache. No credential, integrity or trust decision depends on the hash. |
| [Q20](evidence/README.md#q20) Fixed process invocation | `app.py:5,58–63` | Bandit B404, B603, B607 | False positive for request injection | Low | Fixed arguments, no shell and no request data. Use a build-provided version string if the container should ship without Git. |
| [Q21](evidence/README.md#q21) Bind to all interfaces | `app.py:101–103` | Bandit B104 | False positive in deployment context | Low | The image starts Gunicorn. Binding the container interface is required for ingress. Control exposure with network policy. |

## PoC and verification

1. **Cloud permissions.** Trace the trigger, checked-out revision, credential step and test command in the original workflow. Compare the role name with the trust and action scope in Terraform. Inspect the diff for removal of the privileged event, PR head override, OIDC grant and AWS role. The shared provider remains. Actual role assumption depends on the emitted GitHub subject. A November 2026 commit history alone cannot establish repository creation or subject settings. [GitHub subject formats](https://docs.github.com/en/actions/reference/security/oidc)
2. **Import and search.** Compare Bandit B506 with the pinned parser advisory and follow the loader call before validation. For B608, check whether the search argument is bound separately from SQL. The patch changes only the import path in this comparison. Search still needs bound parameters and a regression test for an author name containing an apostrophe.
3. **History, dependencies and infrastructure.** Compare Gitleaks locations against commit `e4bba21` and the fixture’s only caller. Group audit results by package and advisory ID. For each infrastructure row, check the named source lines against the intended exposure. Confirm effective account restrictions and image contents before release.

### Fresh-database check

I applied the submitted patch to a clean archive of `main`. From the patched directory, I used a temporary database and the Flask test client to reproduce the startup order. The same module import used by Gunicorn leaves the database uninitialized.

```python
import tempfile
from pathlib import Path
from unittest.mock import patch
import app

with tempfile.TemporaryDirectory() as directory:
    app.DB_PATH = str(Path(directory) / "test.db")
    with app.app.test_client() as client, patch.object(app.app, "log_exception"):
        print("Before init", client.get("/health").status_code, client.get("/api/quotes").status_code)
        app.init_db()
        print("After init", client.get("/health").status_code, client.get("/api/quotes").status_code)
```

Health and quotes returned **200 / 500** before setup and **200 / 200** afterward. Run an idempotent schema migration before serving and check database readiness separately from process health. Repeat the check against an empty volume. This test exercised the app locally. The image was not built.

## Fixes

The cloud role ranked first because its permissions span the account.

The YAML import ranked second because public input reaches an affected deserializer and an anonymous write path.

The historical credential requires containment outside Git. Search injection, database startup, packaging and storage still block release.

`fixes.diff` comes from `git diff main..fix/production-security` with whitespace removed on empty context lines. It moves unit tests to ordinary unprivileged PR jobs, removes the unused AWS CI role and policy, and secures import with a bounded authenticated request, safe parsing and validated records. The image uses Python 3.12 to support the updated parser. Provision the import token through a managed secret at deploy time and give it only to the import caller. Without a configured token the route denies access. Limit the route to the service's operator path at ingress.

I installed the patched `requirements-dev.txt` in a clean Python 3.12.11 environment and ran `../quote-test/bin/python -m pytest -q`. All six tests passed with the declared pins, including authenticated import, wrong or missing credentials, and rejecting invalid and oversized records. I also checked Terraform formatting, linted the workflow, applied the submitted diff to a clean archive of `main`, and reran all six tests. The installed package metadata confirms every runtime pin allows Python 3.12. The hosted workflow and cloud IAM state still need an environment check.

If this workflow or key was ever active, disable the privileged workflow and role trust first, revoke active sessions, rotate the historical key, then review CloudTrail and GitHub run activity. Assess and contain any issued credentials and touched resources before deleting the old role or cleaning Git history.

## Release note

1. Block release until the CI role is revoked where deployed and the historical export key is confirmed invalid.
2. Require operator-only import, bound search parameters and a passing fresh-database startup check before release.
3. Keep exports private. Rebuild on a supported base, exclude env and Git files, and pass an image scan before release.
4. By 6 Jan 2027, require IMDSv2 and volume encryption and restrict the Postgres group before attaching a database.
5. By 13 Jan 2027, remove unused Paramiko and Requests and update the remaining low-reachability dependency pins.

## CI gate

Run Gitleaks, Bandit, pip-audit and Checkov on each PR, with a policy check for privileged PR workflows. Block new credentials, high-confidence High/Critical code findings and explicit hazards such as public data buckets and privileged PR execution. Audit the resolved lockfile and block production High/Critical vulnerabilities with available fixes. Flag any required exception for release approval. Scan the built image with Trivy before publishing and promote the scanned digest. Run a full history and dependency/image rescan weekly and open owned tickets for newly disclosed findings. A suppression names the exact fingerprint or rule and line, gives verified context and an expiry, and needs review from security and the owning service team. No blanket path exceptions.
