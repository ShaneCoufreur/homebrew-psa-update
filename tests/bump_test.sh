#!/usr/bin/env bash
# Tests for scripts/bump.sh and scripts/current-version.sh.
# Usage: bash tests/bump_test.sh   (exits non-zero on the first failure)
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FIXTURE="$ROOT/tests/fixtures/psa-update.rb"
BUMP="$ROOT/scripts/bump.sh"
CURRENT="$ROOT/scripts/current-version.sh"

SHA_ARM="$(printf 'a%.0s' {1..64})"
SHA_INTEL="$(printf 'b%.0s' {1..64})"
SHA_LINUX="$(printf 'c%.0s' {1..64})"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $CURRENT_TEST: $*"; exit 1; }
fresh() { cp "$FIXTURE" "$TMP/f.rb"; echo "$TMP/f.rb"; }

# sha256 line that directly follows the url line of a target
sha_after() { grep -A1 -- "-$2.tar.gz\"" "$1" | sed -nE 's/^ *sha256 "([^"]*)".*/\1/p'; }

CURRENT_TEST=bumps_all_fields
f="$(fresh)"
bash "$BUMP" "$f" 1.0.14 "$SHA_ARM" "$SHA_INTEL" "$SHA_LINUX" >/dev/null || fail "exit $?"
! grep -q '^  version ' "$f" || fail "a version line was added (audit: redundant with URL)"
[ "$(bash "$CURRENT" "$f")" = "1.0.14" ] || fail "current-version does not read 1.0.14"
for t in aarch64-apple-darwin x86_64-apple-darwin x86_64-unknown-linux-gnu; do
  grep -q "/download/1.0.14/psa-update-1.0.14-$t.tar.gz\"" "$f" || fail "url for $t not updated"
done
[ "$(sha_after "$f" aarch64-apple-darwin)" = "$SHA_ARM" ] || fail "arm sha wrong"
[ "$(sha_after "$f" x86_64-apple-darwin)" = "$SHA_INTEL" ] || fail "intel sha wrong"
[ "$(sha_after "$f" x86_64-unknown-linux-gnu)" = "$SHA_LINUX" ] || fail "linux sha wrong"
! grep -q '1\.0\.13' "$f" || fail "1.0.13 still present"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=same_version_noop
f="$(fresh)"
out="$(bash "$BUMP" "$f" 1.0.13 "$SHA_ARM" "$SHA_INTEL" "$SHA_LINUX")" || fail "exit $?"
[ "$out" = "up-to-date" ] || fail "expected up-to-date, got '$out'"
cmp -s "$f" "$FIXTURE" || fail "file changed"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=older_version_noop
f="$(fresh)"
out="$(bash "$BUMP" "$f" 1.0.9 "$SHA_ARM" "$SHA_INTEL" "$SHA_LINUX")" || fail "exit $?"
[ "$out" = "up-to-date" ] || fail "expected up-to-date, got '$out'"
cmp -s "$f" "$FIXTURE" || fail "file changed"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=rejects_bad_checksum
for bad in '<!DOCTYPE' "$(printf 'a%.0s' {1..63})"; do
  f="$(fresh)"
  bash "$BUMP" "$f" 1.0.14 "$SHA_ARM" "$bad" "$SHA_LINUX" >/dev/null 2>&1
  rc=$?
  [ "$rc" = 2 ] || fail "expected exit 2 for '$bad', got $rc"
  cmp -s "$f" "$FIXTURE" || fail "file changed for '$bad'"
done
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=current_version
[ "$(bash "$CURRENT" "$FIXTURE")" = "1.0.13" ] || fail "expected 1.0.13"
echo "PASS: $CURRENT_TEST"

echo "ALL PASS"
