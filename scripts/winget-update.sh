#!/usr/bin/env bash
# Submits the latest zeld/psa-update release to microsoft/winget-pkgs with komac,
# at most once per version. Called by .github/workflows/winget.yml.
#
# Environment:
#   GH_TOKEN      token for gh (read-only is enough)
#   WINGET_TOKEN  classic PAT with public_repo, used by komac (required when an update is due)
#   WINGET_FORCE    "true": submit even if a PR for this version already exists
#   WINGET_DRY_RUN  "true": run komac without submitting; manifests go to WINGET_OUT_DIR
#   WINGET_OUT_DIR  default: winget-out
# (Prefixed names: komac itself reads DRY_RUN, OUTPUT_DIRECTORY, GITHUB_TOKEN, ... from the environment.)
#   GITHUB_OUTPUT, GITHUB_STEP_SUMMARY  optional, set by GitHub Actions
#
# Exit 0: submitted, or skipped for a reason that is not a fault (notice/warning printed).
# Exit 1: missing token when an update is due, GitHub API failure, or komac failure.
# Exit 2: invalid upstream tag.
set -euo pipefail

ID=zeld.psa-update
UPSTREAM=zeld/psa-update
VERSION_RE='^[0-9]+(\.[0-9]+)*$'

output() { [ -n "${GITHUB_OUTPUT:-}" ] && echo "$1" >> "$GITHUB_OUTPUT"; return 0; }
summary() { [ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "$1" >> "$GITHUB_STEP_SUMMARY"; return 0; }
skip() { echo "$1"; summary "$2"; output "submitted=false"; exit 0; }

# 1. Latest upstream release.
latest="$(gh release view -R "$UPSTREAM" --json tagName -q .tagName)"
[[ "$latest" =~ $VERSION_RE ]] || { echo "::error::invalid upstream tag '$latest'"; exit 2; }
output "version=$latest"

# 2. Versions already in winget-pkgs.
errf="$(mktemp)"
if ! listing="$(gh api "repos/microsoft/winget-pkgs/contents/manifests/z/zeld/psa-update" \
      --jq '.[] | select(.type=="dir") | .name' 2> "$errf")"; then
  err="$(cat "$errf")"
  if [[ "$err" == *"HTTP 404"* ]]; then
    skip "::notice::$ID is not in winget-pkgs yet; submit the initial manifests in winget/manifests/ first" \
         "$ID is not in winget-pkgs yet."
  fi
  echo "::error::cannot list $ID in winget-pkgs: $err"; exit 1
fi
rm -f "$errf"
current="$(printf '%s\n' "$listing" | grep -E "$VERSION_RE" | sort -V | tail -n1 || true)"
[ -n "$current" ] || skip "::notice::$ID has no version folders in winget-pkgs yet" "$ID has no versions in winget-pkgs yet."
echo "winget: $current, latest upstream: $latest"

# 3. Nothing newer.
highest="$(printf '%s\n%s\n' "$current" "$latest" | sort -V | tail -n1)"
if [ "$latest" = "$current" ] || [ "$highest" = "$current" ]; then
  skip "up-to-date" "$ID $current is up-to-date."
fi

# 4. Upstream uploads assets after creating the release.
zip="psa-update-$latest-x86_64-pc-windows-msvc.zip"
assets="$(gh release view "$latest" -R "$UPSTREAM" --json assets -q '.assets[].name')"
grep -qxF "$zip" <<< "$assets" \
  || skip "::notice::assets for $latest not published yet ($zip missing); will retry on the next run" \
          "$zip not published yet."

# 5. At most one PR per version, whatever its state; WINGET_FORCE=true for a deliberate retry.
if [ "${WINGET_FORCE:-}" != true ]; then
  # Incomplete results (search timed out server-side) must not be read as "no PR".
  prs="$(gh api -X GET search/issues -f q="repo:microsoft/winget-pkgs is:pr in:title $ID $latest" \
        --jq 'if .incomplete_results then error("incomplete search results") else
              (.items[] | [.state, (.pull_request.merged_at // "-"), .html_url, .title] | @tsv) end')"
  version_re="(^|[^0-9.])${latest//./\\.}([^0-9.]|$)"
  open_pr="" merged_pr="" closed_pr=""
  while IFS=$'\t' read -r state merged url title; do
    [ -n "$url" ] || continue
    # winget identifiers are case-insensitive; PR titles may use any casing.
    [[ "${title,,}" == *"${ID,,}"* ]] && [[ "$title" =~ $version_re ]] || continue
    if [ "$state" = open ]; then open_pr="$url"
    elif [ "$merged" != - ]; then merged_pr="$url"
    else closed_pr="$url"
    fi
  done <<< "$prs"
  # Search order is "best match", so decide on all matches: open > merged > closed.
  [ -z "$open_pr" ] || skip "::notice::PR for $ID $latest pending: $open_pr" "PR pending: $open_pr"
  [ -z "$merged_pr" ] || skip "::notice::PR for $ID $latest already merged: $merged_pr" "PR merged: $merged_pr"
  [ -z "$closed_pr" ] || skip \
    "::warning::PR $closed_pr for $ID $latest was closed without merge; check why, then re-run with force" \
    "PR closed without merge: $closed_pr — check it, then re-run with force."
fi

# 6. Token.
if [ -z "${WINGET_TOKEN:-}" ]; then
  echo "::error::WINGET_TOKEN secret is not set; $ID $latest cannot be submitted"
  exit 1
fi

# 7. komac.
url="https://github.com/$UPSTREAM/releases/download/$latest/$zip"
args=(update "$ID" --version "$latest" --urls "$url")
out_dir="${WINGET_OUT_DIR:-winget-out}"
if [ "${WINGET_DRY_RUN:-}" = true ]; then
  args+=(--output "$out_dir" --exit)   # --exit: no interactive prompt, just save the manifests
else
  args+=(--submit)
fi
[ "${WINGET_FORCE:-}" = true ] && args+=(--skip-pr-check)

log="$(mktemp)"
# Token via komac's GITHUB_TOKEN env var, not argv.
GITHUB_TOKEN="$WINGET_TOKEN" komac "${args[@]}" 2>&1 | tee "$log"
pr="$(grep -oE 'https://github.com/microsoft/winget-pkgs/pull/[0-9]+' "$log" | head -n1 || true)"
rm -f "$log"

if [ "${WINGET_DRY_RUN:-}" = true ]; then
  summary "Dry run for $ID $latest: manifests in $out_dir."
  output "submitted=false"
else
  summary "Submitted $ID $latest: ${pr:-PR URL not found in komac output}"
  output "submitted=true"
fi
