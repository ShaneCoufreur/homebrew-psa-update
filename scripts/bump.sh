#!/usr/bin/env bash
# Rewrites the release URLs (which carry the version) and checksums of the psa-update formula.
#
# Usage: scripts/bump.sh <formula-path> <new-version> \
#          <sha-aarch64-apple-darwin> <sha-x86_64-apple-darwin> <sha-x86_64-unknown-linux-gnu>
#
# Exit 0: formula rewritten, or unchanged with "up-to-date" when new-version <= current.
# Exit 2: invalid input or unexpected formula layout; the formula is left untouched.
set -euo pipefail

die() { echo "bump.sh: $*" >&2; exit 2; }

[ $# -eq 5 ] || die "expected 5 arguments, got $#"
formula="$1" new="$2"
targets=(aarch64-apple-darwin x86_64-apple-darwin x86_64-unknown-linux-gnu)
shas=("$3" "$4" "$5")

[[ "$new" =~ ^[0-9]+(\.[0-9]+)*$ ]] || die "invalid version '$new'"
for i in 0 1 2; do
  [[ "${shas[$i]}" =~ ^[0-9a-f]{64}$ ]] || die "invalid checksum for ${targets[$i]}: '${shas[$i]}'"
done

current="$(bash "$(dirname "$0")/current-version.sh" "$formula")" || die "cannot read current version"

highest="$(printf '%s\n%s\n' "$current" "$new" | sort -V | tail -n1)"
if [ "$new" = "$current" ] || [ "$highest" = "$current" ]; then
  echo "up-to-date"
  exit 0
fi

for t in "${targets[@]}"; do
  [ "$(grep -c -- "-$t\.tar\.gz\"" "$formula")" = 1 ] || die "expected exactly one url for $t"
  grep -A1 -- "-$t\.tar\.gz\"" "$formula" | tail -n1 | grep -qE '^ *sha256 "' \
    || die "url for $t is not followed by a sha256 line"
done

cur_re="${current//./\\.}"
args=(-e "s#/download/$cur_re/psa-update-$cur_re-#/download/$new/psa-update-$new-#")
for i in 0 1 2; do
  args+=(-e "/-${targets[$i]}\.tar\.gz\"/{n;s/sha256 \"[^\"]*\"/sha256 \"${shas[$i]}\"/;}")
done

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
sed -E "${args[@]}" "$formula" > "$tmp"
mv "$tmp" "$formula"
trap - EXIT
echo "bumped $current -> $new"
