#!/usr/bin/env bash
# Tests for scripts/winget-update.sh, with stub gh and komac first on PATH.
# Usage: bash tests/winget_update_test.sh   (exits non-zero on the first failure)
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPDATE="$ROOT/scripts/winget-update.sh"
URL_1014="https://github.com/zeld/psa-update/releases/download/1.0.14/psa-update-1.0.14-x86_64-pc-windows-msvc.zip"
ZIP_1014="psa-update-1.0.14-x86_64-pc-windows-msvc.zip"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/bin"

# Stub gh, driven by STUB_* variables:
#   STUB_TAG       latest upstream tag
#   STUB_WINGET    "404", "error", or the version dirs in winget-pkgs (one per line)
#   STUB_ASSETS    asset names of the release (one per line)
#   STUB_PRS       search results as "state<TAB>merged_at (or -)<TAB>url<TAB>title" lines
#   STUB_SEARCH    "error" to make the PR search fail
#   STUB_SEARCH_JSON  raw search API response; the script's --jq filter is applied with jq
cat > "$TMP/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  "release view -R zeld/psa-update --json tagName -q .tagName") echo "$STUB_TAG" ;;
  "release view "*" -R zeld/psa-update --json assets -q .assets[].name") printf '%s\n' "$STUB_ASSETS" ;;
  "api repos/microsoft/winget-pkgs/contents/manifests/z/zeld/psa-update "*)
    case "$STUB_WINGET" in
      404) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
      error) echo "gh: Server Error (HTTP 502)" >&2; exit 1 ;;
      *) printf '%s\n' "$STUB_WINGET" ;;
    esac ;;
  "api -X GET search/issues "*)
    [ "${STUB_SEARCH:-}" = error ] && { echo "gh: API rate limit exceeded (HTTP 403)" >&2; exit 1; }
    if [ -n "${STUB_SEARCH_JSON:-}" ]; then
      # Apply the script's real --jq filter to a raw API response, as gh does (raw output).
      while [ $# -gt 0 ] && [ "$1" != --jq ]; do shift; done
      jq -r "$2" <<< "$STUB_SEARCH_JSON"; exit $?
    fi
    [ -n "${STUB_PRS:-}" ] && printf '%b\n' "$STUB_PRS"
    exit 0 ;;
  *) echo "stub gh: unexpected call: $*" >&2; exit 99 ;;
esac
EOF
cat > "$TMP/bin/komac" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$KOMAC_LOG"
echo "${GITHUB_TOKEN:-}" > "$KOMAC_LOG.token"
[ "${STUB_KOMAC:-}" = fail ] && { echo "komac: error: 422 Unprocessable Entity" >&2; exit 1; }
echo "Pull request: https://github.com/microsoft/winget-pkgs/pull/4242"
EOF
chmod +x "$TMP/bin/gh" "$TMP/bin/komac"

fail() { echo "FAIL: $CURRENT_TEST: $*"; echo "--- output:"; cat "$TMP/out"; exit 1; }

# run: resets state, applies the given VAR=value pairs, runs the script; sets $rc.
run() {
  rm -f "$TMP/komac.log" "$TMP/komac.log.token" "$TMP/gh_output" "$TMP/summary"
  env -i PATH="$TMP/bin:$PATH" HOME="$HOME" KOMAC_LOG="$TMP/komac.log" \
    GITHUB_OUTPUT="$TMP/gh_output" GITHUB_STEP_SUMMARY="$TMP/summary" \
    STUB_TAG=1.0.14 STUB_WINGET=1.0.13 STUB_ASSETS="$ZIP_1014" STUB_PRS= STUB_SEARCH= STUB_SEARCH_JSON= \
    WINGET_TOKEN=tok WINGET_FORCE= WINGET_DRY_RUN= WINGET_OUT_DIR="$TMP/winget-out" \
    "$@" bash "$UPDATE" > "$TMP/out" 2>&1
  rc=$?
}
komac_called() { [ -f "$TMP/komac.log" ]; }
komac_args() { tr '\n' ' ' < "$TMP/komac.log" | sed 's/ $//'; }
out_has() { grep -qF -- "$1" "$TMP/out"; }

CURRENT_TEST=not_in_winget
run STUB_WINGET=404
[ "$rc" = 0 ] || fail "exit $rc"
out_has "::notice::" && out_has "not in winget-pkgs yet" || fail "no notice"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=winget_listing_error_fails
run STUB_WINGET=error
[ "$rc" = 1 ] || fail "exit $rc, want 1"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=up_to_date
run STUB_WINGET=1.0.14
[ "$rc" = 0 ] || fail "exit $rc"
out_has "up-to-date" || fail "no up-to-date"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=older_upstream
run STUB_TAG=1.0.9 STUB_WINGET=1.0.13
[ "$rc" = 0 ] || fail "exit $rc"
out_has "up-to-date" || fail "no up-to-date"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=ignores_non_version_entries
run STUB_WINGET="$(printf '1.0.13\n.github\nlatest')"
[ "$rc" = 0 ] || fail "exit $rc"
komac_called || fail "komac not called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=assets_missing
run STUB_ASSETS="psa-update-1.0.14-x86_64-apple-darwin.tar.gz"
[ "$rc" = 0 ] || fail "exit $rc"
out_has "::notice::" && out_has "not published yet" || fail "no notice"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=pr_open
run STUB_PRS="open\t-\thttps://github.com/microsoft/winget-pkgs/pull/1\tNew version: zeld.psa-update version 1.0.14"
[ "$rc" = 0 ] || fail "exit $rc"
out_has "::notice::" && out_has "pull/1" || fail "no notice with url"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=pr_closed_unmerged
run STUB_PRS="closed\t-\thttps://github.com/microsoft/winget-pkgs/pull/2\tNew version: zeld.psa-update version 1.0.14"
[ "$rc" = 0 ] || fail "exit $rc"
out_has "::warning::" && out_has "pull/2" || fail "no warning with url"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=pr_merged
run STUB_PRS="closed\t2026-12-01T10:00:00Z\thttps://github.com/microsoft/winget-pkgs/pull/3\tNew version: zeld.psa-update version 1.0.14"
[ "$rc" = 0 ] || fail "exit $rc"
out_has "::notice::" && out_has "pull/3" || fail "no notice with url"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=pr_title_case_insensitive
run STUB_PRS="open	-	https://github.com/microsoft/winget-pkgs/pull/7	New version: Zeld.PSA-Update version 1.0.14"
[ "$rc" = 0 ] || fail "exit $rc"
out_has "pull/7" || fail "PR with differently cased identifier not recognised"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=pr_open_wins_over_closed
run STUB_PRS="closed\t-\thttps://github.com/microsoft/winget-pkgs/pull/8\tNew version: zeld.psa-update version 1.0.14\nopen\t-\thttps://github.com/microsoft/winget-pkgs/pull/9\tNew version: zeld.psa-update version 1.0.14"
[ "$rc" = 0 ] || fail "exit $rc"
out_has "::notice::" && out_has "pull/9" || fail "open PR not reported"
! out_has "::warning::" || fail "warned about the closed PR while one is open"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=search_filter_on_api_json
run STUB_SEARCH_JSON='{"incomplete_results":false,"items":[{"state":"closed","pull_request":{"merged_at":"2026-12-01T10:00:00Z"},"html_url":"https://github.com/microsoft/winget-pkgs/pull/10","title":"New version: zeld.psa-update version 1.0.14"}]}'
[ "$rc" = 0 ] || fail "exit $rc"
out_has "already merged" && out_has "pull/10" || fail "merged PR from API JSON not recognised"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=search_incomplete_fails
run STUB_SEARCH_JSON='{"incomplete_results":true,"items":[]}'
[ "$rc" != 0 ] || fail "incomplete search results read as 'no PR'"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=pr_guard_exact_version
run STUB_PRS="open\t-\thttps://github.com/microsoft/winget-pkgs/pull/5\tNew version: zeld.psa-update version 1.0.1\nopen\t-\thttps://github.com/microsoft/winget-pkgs/pull/6\tNew version: zeld.psa-update version 1.0.140"
[ "$rc" = 0 ] || fail "exit $rc"
komac_called || fail "komac not called (substring match)"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=force
run WINGET_FORCE=true STUB_PRS="open\t-\thttps://github.com/microsoft/winget-pkgs/pull/1\tNew version: zeld.psa-update version 1.0.14"
[ "$rc" = 0 ] || fail "exit $rc"
komac_called || fail "komac not called"
grep -qx -- '--skip-pr-check' "$TMP/komac.log" || fail "komac's own PR check not skipped"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=search_error_fails
run STUB_SEARCH=error
[ "$rc" = 1 ] || fail "exit $rc, want 1"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=token_missing
run WINGET_TOKEN=
[ "$rc" = 1 ] || fail "exit $rc, want 1"
out_has "::error::" || fail "no error annotation"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=submits
run
[ "$rc" = 0 ] || fail "exit $rc"
[ "$(komac_args)" = "update zeld.psa-update --version 1.0.14 --urls $URL_1014 --submit" ] \
  || fail "komac args: $(komac_args)"
[ "$(cat "$TMP/komac.log.token")" = tok ] || fail "token not passed to komac via GITHUB_TOKEN"
grep -qx 'submitted=true' "$TMP/gh_output" || fail "submitted output"
grep -qx 'version=1.0.14' "$TMP/gh_output" || fail "version output"
grep -qF 'https://github.com/microsoft/winget-pkgs/pull/4242' "$TMP/summary" || fail "PR url not in summary"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=dry_run
run WINGET_DRY_RUN=true
[ "$rc" = 0 ] || fail "exit $rc"
komac_called || fail "komac not called"
! grep -qx -- '--submit' "$TMP/komac.log" || fail "--submit passed on dry run"
[ "$(komac_args)" = "update zeld.psa-update --version 1.0.14 --urls $URL_1014 --output $TMP/winget-out --exit" ] \
  || fail "komac args: $(komac_args)"
grep -qx 'submitted=false' "$TMP/gh_output" || fail "submitted output"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=komac_failure_fails
run STUB_KOMAC=fail
[ "$rc" = 1 ] || fail "exit $rc, want 1"
! grep -qx 'submitted=true' "$TMP/gh_output" || fail "reported as submitted"
echo "PASS: $CURRENT_TEST"

CURRENT_TEST=rejects_bad_tag
run STUB_TAG=v1.0.15
[ "$rc" = 2 ] || fail "exit $rc, want 2"
! komac_called || fail "komac called"
echo "PASS: $CURRENT_TEST"

echo "ALL PASS"
