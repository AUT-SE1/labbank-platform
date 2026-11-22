#!/usr/bin/env bash
# Every deployed service must be pinned to an immutable image: lowercase, a version or sha tag,
# and a digest. Exit 1 on the first bad line.
set -u
cd "$(dirname "$0")/.."
. scripts/lib.sh
fail() { echo "::error file=versions.env::$1"; exit 1; }

for s in $SERVICES; do
  img=$(image_of "$s")
  [ -z "$img" ] && { echo "-     $s (not deployed)"; continue; }
  case "$img" in *latest*) fail "$s: 'latest' is not allowed" ;; esac
  [ "$img" = "$(printf '%s' "$img" | tr 'A-Z' 'a-z')" ] || fail "$s: image names must be lowercase"
  echo "$img" | grep -Eq "^ghcr\.io/[a-z0-9._-]+/labbank-${s}:(sha-[0-9a-f]{7,40}|[0-9]+\.[0-9]+\.[0-9]+)@sha256:[0-9a-f]{64}$" \
    || fail "$s: expected ghcr.io/<owner>/labbank-${s}:<X.Y.Z|sha-xxxxxxx>@sha256:<digest>"
  echo "ok    $s  $img"
done
[ -n "$(deployed)" ] || echo "no service deployed yet"
