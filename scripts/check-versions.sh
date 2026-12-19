#!/usr/bin/env bash
# versions.env must describe exactly the six services, once each, and every deployed service must
# be pinned to an immutable, PUBLIC image whose tag really points to the pinned digest.
# Exit 1 on the first problem. CHECK_REGISTRY=0 skips the GHCR lookups (offline laptop).
set -u
cd "$(dirname "$0")/.."
. scripts/lib.sh
fail() { echo "::error file=versions.env::$1"; exit 1; }

# 1. Shape of the file: only known keys, each exactly once.
expected=""
for s in $SERVICES; do expected="$expected $(echo "$s" | tr 'a-z' 'A-Z')_IMAGE"; done
for key in $(grep -E '^[A-Za-z0-9_]+=' versions.env | cut -d= -f1); do
  case " $expected " in *" $key "*) ;; *) fail "unknown key $key (only:$expected)" ;; esac
done
for key in $expected; do
  n=$(grep -cE "^${key}=" versions.env)
  [ "$n" = 1 ] || fail "$key appears $n times; change the existing line, do not add a new one"
done

# Digest that a public GHCR tag points to (empty if the tag or the package is not public).
registry_digest() {
  local repo=$1 tag=$2 token
  token=$(curl -fsS -m 10 "https://ghcr.io/token?scope=repository:${repo}:pull" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
  [ -n "$token" ] || return 0
  curl -fsSI -m 10 -H "Authorization: Bearer ${token}" \
    -H "Accept: application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.v2+json" \
    "https://ghcr.io/v2/${repo}/manifests/${tag}" 2>/dev/null \
    | tr -d '\r' | sed -n 's/^[Dd]ocker-[Cc]ontent-[Dd]igest: *//p'
}

# 2. Every deployed line.
for s in $SERVICES; do
  img=$(image_of "$s")
  [ -z "$img" ] && { echo "-     $s (not deployed)"; continue; }
  case "$img" in *latest*) fail "$s: 'latest' is not allowed" ;; esac
  [ "$img" = "$(printf '%s' "$img" | tr 'A-Z' 'a-z')" ] || fail "$s: image names must be lowercase"
  echo "$img" | grep -Eq "^ghcr\.io/[a-z0-9._-]+/labbank-${s}:(sha-[0-9a-f]{7,40}|[0-9]+\.[0-9]+\.[0-9]+)@sha256:[0-9a-f]{64}$" \
    || fail "$s: expected ghcr.io/<owner>/labbank-${s}:<X.Y.Z|sha-xxxxxxx>@sha256:<digest>"
  if [ "${CHECK_REGISTRY:-1}" != 0 ]; then
    name=${img%@*}; digest=${img#*@}; repo=${name#ghcr.io/}; repo=${repo%:*}; tag=${name##*:}
    got=$(registry_digest "$repo" "$tag")
    [ -n "$got" ] || fail "$s: tag $tag of ghcr.io/$repo not found, or the package is not public"
    [ "$got" = "$digest" ] || fail "$s: tag $tag points to $got, not to the pinned $digest"
  fi
  echo "ok    $s  $img"
done
[ -n "$(deployed)" ] || echo "no service deployed yet"
