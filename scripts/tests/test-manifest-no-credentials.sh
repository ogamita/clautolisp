#!/bin/bash
# Regression: scripts/make-manifest.sh must never write a credential embedded in
# the origin remote URL into the provenance manifest. A CI checkout's origin is
# https://gitlab-ci-token:<token>@gitlab.com/... and that token must not reach a
# published manifest (it did, through documentation 2.4.52, pjb 2026-12-17).
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
script="$root/scripts/make-manifest.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

secret='glcbt-SECRETTOKENvalue12345'

fail() { echo "FAIL: $1" >&2; exit 1; }

# --- 1. git-checkout path: tokenised origin is stripped -----------------
repo="$work/repo"
mkdir -p "$repo"
(
  cd "$repo"
  git init -q
  git config user.email t@example.invalid
  git config user.name tester
  echo x > f
  git add f
  git commit -qm init
  git remote add origin "https://gitlab-ci-token:${secret}@gitlab.com/ogamita/clautolisp.git"
)
out=$(cd "$repo" && MANIFEST_PROJECT=clautolisp sh "$script" documentation)
printf '%s\n' "$out" | grep -q "$secret" && fail "token leaked from a git checkout origin"
printf '%s\n' "$out" | grep -Eq '^origin: +https://gitlab\.com/ogamita/clautolisp\.git$' \
  || fail "sanitised origin not recorded (git path)"

# --- 2. tarball path: a leaky manifest-sources.txt is not propagated -----
# A build from an unpacked source tarball reads provenance from
# manifest-sources.txt; an older leaky build may have written the token there.
tar="$work/tarball"
mkdir -p "$tar"
cat > "$tar/manifest-sources.txt" <<EOF
origin: https://gitlab-ci-token:${secret}@gitlab.com/ogamita/clautolisp.git
commit: deadbeef
commit-date: 2026-12-17T00:00:00+00:00
describe: release-2.4.52
release: release-2.4.52
ref: detached HEAD
tree: clean
EOF
out=$(cd "$tar" && MANIFEST_PROJECT=clautolisp sh "$script" documentation)
printf '%s\n' "$out" | grep -q "$secret" && fail "token leaked from manifest-sources.txt"
printf '%s\n' "$out" | grep -Eq '^origin: +https://gitlab\.com/ogamita/clautolisp\.git$' \
  || fail "sanitised origin not recorded (tarball path)"

# --- 3. a clean origin and an scp-style remote are left intact -----------
san() { printf '%s' "$1" | sed -E 's#^([A-Za-z][A-Za-z0-9+.-]*://)[^/]*@#\1#'; }
[ "$(san 'https://gitlab.com/ogamita/clautolisp.git')" = 'https://gitlab.com/ogamita/clautolisp.git' ] \
  || fail "a credential-free https origin must be unchanged"
[ "$(san 'git@gitlab.com:ogamita/clautolisp.git')" = 'git@gitlab.com:ogamita/clautolisp.git' ] \
  || fail "an scp-style origin (no secret) must be unchanged"

echo "PASS: make-manifest.sh records no embedded credentials"
