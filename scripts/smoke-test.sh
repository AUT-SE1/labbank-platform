#!/usr/bin/env bash
# After a deploy: every deployed service must answer /ready. When S1-S4 are all deployed,
# also run one internal transfer end to end (milestone M7). Seed ids come from smoke.env.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/lib.sh

for s in $SERVICES; do
  [ -z "$(image_of "$s")" ] && continue
  port=$(port_of "$s")
  for i in $(seq 1 60); do
    if curl -fsS -m 3 "http://localhost:${port}/ready" >/dev/null 2>&1; then
      echo "ready  $s (:${port})"
      break
    fi
    if [ "$i" = 60 ]; then
      echo "::error::$s did not become ready on :${port}/ready"
      exit 1
    fi
    sleep 2
  done
done

for s in account ledger payment risk; do
  if [ -z "$(image_of "$s")" ]; then
    echo "M7 skipped: $s is not deployed yet"
    exit 0
  fi
done

. ./smoke.env
key=$(cat /proc/sys/kernel/random/uuid)
body=$(printf '{"from_account_id":"%s","to_iban":"%s","amount":{"amount":1000,"currency":"IRR"}}' \
  "$FROM_ACCOUNT_ID" "$TO_IBAN")
resp=$(curl -sS -X POST "http://localhost:8083/api/v1/transfers" \
  -H "Content-Type: application/json" -H "Idempotency-Key: ${key}" -d "$body")
echo "M7 response: $resp"
status=$(echo "$resp" | jq -r '.status // empty')
if [ "$status" != "COMPLETED" ]; then
  echo "::error::M7 internal transfer did not complete (status: ${status:-none})"
  exit 1
fi
echo "M7 OK"
