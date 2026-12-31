# Quote service — evidence

The findings include the results. These optional steps refer to the original exercise files and local checks. Source captures stay private.

## Q01

**Pull request tests can run with unrestricted AWS access**

1. Open .github/workflows/ci.yml on main. Read the trigger, token permission and checked-out revision.
2. Follow the role name from the credentials step to infra/main.tf. Check the subject condition and the allowed actions and resources.
3. Compare the original with [fixes.diff](../fixes.diff). Confirm that PR tests no longer request an AWS token or assume the role.

## Q02

**The public import route uses an unsafe YAML reader**

1. Read app.py lines 84–88 on main. Locate the input, the parser and the first type check in that order.
2. Match the package pin on line 4 to the dependency audit. Compare Bandit B506 with [CVE-2020-14343](https://nvd.nist.gov/vuln/detail/cve-2020-14343).
3. Inspect the patch. Confirm it checks access before parsing and uses a safe loader. Run the patched tests with normal and invalid input.

## Q03

**Deleting the AWS key from the latest file left a copy in Git**

1. Run the redacted history scan described in the [scan report](../SCAN.md#scans-and-evidence). Look for the two config.py alerts.
2. Compare their locations. Both refer to the same configuration revision, 9452476. Count one credential pair.
3. Run `git log --format=%h main -- config.py`. Confirm that e4bba21 follows the affected revision. Keep the separate test fixture out of this count.

## Q04

**The import route can write without an access check**

1. Read the route declaration through the first database call. Look for a caller check and a request-size setting.
2. Follow the record loop to the commit. Check which fields are validated before the first write.
3. Compare [fixes.diff](../fixes.diff) with the tests. Confirm that requests without a token or with the wrong token are rejected and invalid records fail.

## Q05

**The search builds SQL directly from the author field**

1. Open the search function on main. Follow author from request.args into the query on line 79.
2. Read the execute call. Check whether the search value is supplied separately from the SQL statement.
3. Compare the source with Bandit B608 and [fixes.diff](../fixes.diff). The selected patch leaves this search code unchanged.

## Q06

**The image build can include local credentials and Git history**

1. Read Dockerfile lines 6–7 and the build note on README.md line 11.
2. List tracked files on main. Check for .env and .dockerignore. Inspect .gitignore for an entry covering .env.
3. Compare the expected inputs with the file list. Neither .env nor .dockerignore is present. The Git ignore file also omits .env.

## Q07

**The export policy allows anyone to read objects**

1. Find the exports bucket and the policy that names it.
2. Read the effect, principal, action and resource together on lines 38–41. The object wildcard covers the bucket contents.
3. Check the handoff for effective account restrictions. They are not supplied. Record a policy exposure without claiming a successful download.

## Q08

**The database port allows every IPv4 address**

1. Find the database security group in infra/main.tf. Inspect the incoming rule, not the outbound rule.
2. Read both port values and the source range. Follow the group reference to the application server on line 73.
3. Compare the application’s SQLite connection with the declared rule. No running PostgreSQL service is shown.

## Q09

**The instance allows metadata requests without a token**

1. Locate the application instance in infra/main.tf at line 69.
2. Read metadata_options. Confirm that the endpoint is enabled and http_tokens is optional.
3. Review the rest of the instance for a profile. Keep the finding limited to the token setting because no attached role is shown.

## Q10

**The root disk does not explicitly require encryption**

1. Find root_block_device within the application instance.
2. Read the entire block, including its closing brace. It sets a size of 20 and gives no encryption setting.
3. Check the handoff for an account encryption default or image encryption evidence. Neither is supplied.

## Q11

**The health check passed while the quotes route failed**

1. Apply [fixes.diff](../fixes.diff) to a clean copy of main. Install the patched development requirements and run `python -m pytest -q`.
2. Use the [temporary database check](../SCAN.md#fresh-database-check). Call /health and /api/quotes before running init_db().
3. Run init_db() and repeat the same two calls. Compare 200 and 500 before the change with 200 and 200 afterward.

## Q12

**The original Python base is out of support**

1. Read the FROM line and check Python 3.8 against the [Python release schedule](https://devguide.python.org/versions/).
2. Check the installed PyYAML package metadata in the patched environment. Compare its Requires-Python field with the old base.
3. Confirm the local test interpreter is Python 3.12.11 and run the patched tests. The image still needs its own build and scan.

## Q13

**Flask has a session caching advisory**

1. Match the Flask line in the runtime requirements to its entry in pip-audit-runtime.json.
2. Read the advisory ID in the dependency audit. Check the route handlers for session access.
3. Compare the cache code with a session-specific response. The supplied cache serves a common list of quotes.

## Q14

**Werkzeug has four Windows path advisories**

1. Find the Werkzeug pin on line 2 and match it to the runtime scan.
2. Count distinct advisory IDs. Review the operating system and file handling conditions for each.
3. Compare those conditions with the Docker image and Flask routes. The supplied service does not show that combination.

## Q15

**Paramiko is pinned but has no visible caller**

1. Match line 5 of the runtime requirements to the dependency audit.
2. Review the four IDs. Search the tracked Python files for a Paramiko import or SSH server setup.
3. Check the boundary of the review. The supplied service has no caller, but external tasks were not available.

## Q16

**A development-only Requests pin has five advisories**

1. Locate Requests in the development requirements. Confirm it is absent from the direct production pins.
2. Match its version to the development audit and count unique IDs.
3. Review the tests for imports and calls. Record the limited current exposure separately from the package version.

## Q17

**The test runner has a temporary-directory advisory**

1. Read the pytest pin in the development requirements.
2. Match it to the development scan and note the reported advisory.
3. Read runs-on in the workflow. Compare the hosted worker with the shared-system conditions described by the advisory.

## Q18

**A test file triggered the AWS key scanner**

1. Compare the history alert’s file and commit with [Q03](#q03). This alert points to the fixture in commit 5f7f06f.
2. Find the only test that opens the JSON file. Read the comment and assertion.
3. Verify the test compares field names only and makes no authentication call. Keep the historical configuration finding open.

## Q19

**MD5 is used only for a cache lookup**

1. Find Bandit B324 at app.py line 50.
2. Read the helper and locate every call to cache_key in the source.
3. Follow the returned value into the in-memory dictionary. The input is fixed and the result names a cache entry.

## Q20

**The version route runs a fixed command**

1. Compare Bandit B404, B603 and B607 with the import and version handler.
2. Read each argument and look for request fields or shell expansion.
3. Confirm the command uses a fixed list and no shell. Record the separate dependency on finding Git in the runtime environment.

## Q21

**The development bind address is not the image entry point**

1. Find the app.run call at line 103 and read the condition above it.
2. Compare that script entry point with the command at the end of the Dockerfile.
3. Confirm Gunicorn imports the application. Review ingress and security groups separately before drawing conclusions about public reachability.
