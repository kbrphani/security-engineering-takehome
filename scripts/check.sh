#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

terraform fmt -check -recursive .
for directory in part1-cloudflare part1-cloudflare/network part3-secrets/terraform; do
  terraform -chdir="$directory" init -backend=false -input=false -lockfile=readonly -no-color
  terraform -chdir="$directory" validate -no-color
done

terraform -chdir=part1-cloudflare test -no-color
python3 scripts/check-dns.py
python3 scripts/check-yaml.py
python3 scripts/check-evidence.py
python3 part3-secrets/ci/test_guard.py
actionlint -color .github/workflows/check.yml part3-secrets/ci/deploy.yml
gitleaks git --redact --no-banner --log-opts=--all .
gitleaks dir --redact --no-banner .
git diff --check
