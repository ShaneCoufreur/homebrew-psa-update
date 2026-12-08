#!/usr/bin/env bash
# Renders the winget manifests for zeld.psa-update <version> from winget/templates/.
# Used once for the initial (new-package) submission to microsoft/winget-pkgs;
# later versions are submitted by the winget workflow via komac.
#
# Usage: scripts/winget-initial.sh <version> [<zip-sha256>] [<out-root>]
#   Without a sha, the Windows zip is downloaded and hashed.
#   out-root defaults to winget/manifests; output goes to <out-root>/z/zeld/psa-update/<version>/.
#
# Exit 0: manifests written. Exit 2: invalid input; nothing written.
set -euo pipefail

die() { echo "winget-initial.sh: $*" >&2; exit 2; }

root="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -ge 1 ] && [ $# -le 3 ] || die "expected 1 to 3 arguments, got $#"
version="$1" sha="${2:-}" out="${3:-$root/winget/manifests}"

[[ "$version" =~ ^[0-9]+(\.[0-9]+)*$ ]] || die "invalid version '$version'"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if [ -z "$sha" ]; then
  url="https://github.com/zeld/psa-update/releases/download/$version/psa-update-$version-x86_64-pc-windows-msvc.zip"
  curl -fsSL -o "$tmp/asset.zip" "$url" || die "cannot download $url"
  sha="$(sha256sum "$tmp/asset.zip" | cut -d' ' -f1)"
fi
[[ "$sha" =~ ^[0-9a-fA-F]{64}$ ]] || die "invalid sha256 '$sha'"
sha="$(printf '%s' "$sha" | tr 'a-f' 'A-F')"

mkdir "$tmp/render"
for t in "$root"/winget/templates/*.yaml; do
  sed -e "s/{{VERSION}}/$version/g" -e "s/{{SHA256}}/$sha/g" "$t" > "$tmp/render/$(basename "$t")"
done
! grep -q '{{' "$tmp"/render/*.yaml || die "unfilled placeholder in templates"

dest="$out/z/zeld/psa-update/$version"
mkdir -p "$dest"
cp "$tmp"/render/*.yaml "$dest/"
echo "wrote $dest"
