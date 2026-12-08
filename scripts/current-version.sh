#!/usr/bin/env bash
# Prints the formula's version, read from its release URLs (the formula has no
# version line: brew audit flags it as redundant). Fails unless all URLs agree.
# Usage: scripts/current-version.sh <formula-path>
set -euo pipefail
versions="$(sed -nE 's#^ *url "https://github.com/zeld/psa-update/releases/download/([^/]+)/.*#\1#p' "$1" | sort -u)"
[ -n "$versions" ] && [ "$(printf '%s\n' "$versions" | wc -l)" -eq 1 ] || {
  echo "current-version.sh: expected one version across URLs, got: ${versions:-none}" >&2
  exit 2
}
echo "$versions"
