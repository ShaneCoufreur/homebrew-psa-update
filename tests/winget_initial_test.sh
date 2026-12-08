#!/usr/bin/env bash
# Tests for scripts/winget-initial.sh.
# Usage: bash tests/winget_initial_test.sh   (exits non-zero on the first failure)
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
INITIAL="$ROOT/scripts/winget-initial.sh"
SHA="$(printf 'a%.0s' {1..64})"
SHA_UPPER="$(printf 'A%.0s' {1..64})"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $CURRENT_TEST: $*"; exit 1; }
outroot() { mktemp -d "$TMP/out.XXXX"; }
empty() { [ -z "$(find "$1" -mindepth 1 -print -quit)" ]; }

CURRENT_TEST=renders_all_files
o="$(outroot)"
bash "$INITIAL" 1.0.14 "$SHA" "$o" >/dev/null || fail "exit $?"
d="$o/z/zeld/psa-update/1.0.14"
for f in zeld.psa-update.yaml zeld.psa-update.installer.yaml zeld.psa-update.locale.en-US.yaml; do
  [ -f "$d/$f" ] || fail "$f missing"
  grep -q '^PackageIdentifier: zeld.psa-update$' "$d/$f" || fail "$f: identifier"
  grep -q '^PackageVersion: 1.0.14$' "$d/$f" || fail "$f: version"
done
i="$d/zeld.psa-update.installer.yaml"
grep -q "InstallerSha256: $SHA_UPPER\$" "$i" || fail "sha not uppercase/present"
grep -qF 'psa-update-1.0.14-x86_64-pc-windows-msvc\psa-update.exe' "$i" || fail "nested path"
grep -qF 'https://github.com/zeld/psa-update/releases/download/1.0.14/psa-update-1.0.14-x86_64-pc-windows-msvc.zip' "$i" || fail "url"
grep -qF 'Microsoft.VCRedist.2015+.x64' "$i" || fail "vcredist dependency"
grep -q '^Publisher: zeld$' "$d/zeld.psa-update.locale.en-US.yaml" || fail "publisher"
! grep -rq '{{' "$o" || fail "unfilled placeholder"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=rejects_bad_version
o="$(outroot)"
bash "$INITIAL" v1.0.14 "$SHA" "$o" >/dev/null 2>&1; rc=$?
[ "$rc" = 2 ] || fail "exit $rc, want 2"
empty "$o" || fail "output written"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=rejects_bad_sha
o="$(outroot)"
bash "$INITIAL" 1.0.14 "${SHA:1}" "$o" >/dev/null 2>&1; rc=$?
[ "$rc" = 2 ] || fail "exit $rc, want 2"
empty "$o" || fail "output written"
echo "PASS: $CURRENT_TEST"

echo "ALL PASS"
