# Shared helpers. Sourced by the other scripts; run from the repository root.
SERVICES="account ledger payment risk settlement reconciliation"

port_of() {
  case "$1" in
    account) echo 8081 ;; ledger) echo 8082 ;; payment) echo 8083 ;;
    risk) echo 8084 ;; settlement) echo 8085 ;; reconciliation) echo 8086 ;;
  esac
}

# Image line of one service from versions.env (empty if not deployed).
image_of() {
  local key
  key="$(echo "$1" | tr 'a-z' 'A-Z')_IMAGE"
  grep -E "^${key}=" versions.env | tail -1 | cut -d= -f2- | tr -d '\r '
}

# Services that have an image in versions.env, comma-separated (for COMPOSE_PROFILES).
deployed() {
  local s out=""
  for s in $SERVICES; do
    [ -n "$(image_of "$s")" ] && out="${out:+$out,}$s"
  done
  echo "$out"
}

compose() {
  COMPOSE_PROFILES="$(deployed)" docker compose --env-file versions.env --env-file .env "$@"
}
