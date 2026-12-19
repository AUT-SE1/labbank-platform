#!/usr/bin/env bash
# After a deploy: every deployed service must answer /ready (this part always blocks).
# When S1-S4 are all deployed, also run one internal transfer end to end (milestone M7):
# log in to S1 as the seed customer, create the transfer in S3 with that token, then poll it
# until it reaches a final status. Seed values come from smoke.env.
# M7 only warns until the teams have wired service-to-service credentials (session 12);
# set M7_REQUIRED=true (repository variable, or in the environment) to make it block.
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
m7_fail() {
  if [ "${M7_REQUIRED:-false}" = "true" ]; then
    echo "::error::M7: $1"
    exit 1
  fi
  echo "::warning::M7 (not blocking yet): $1"
  exit 0
}

# 1. Customer token from S1 (POST /api/v1/auth/login).
login=$(curl -sS -m 10 -X POST "http://localhost:8081/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "$(printf '{"national_code":"%s","password":"%s"}' "$SEED_NATIONAL_CODE" "$SEED_PASSWORD")") \
  || m7_fail "S1 login did not answer"
token=$(echo "$login" | jq -r '.access_token // empty' 2>/dev/null || true)
[ -n "$token" ] || m7_fail "S1 login returned no access_token: $login"

# 2. Create the transfer in S3 (contract: openapi/Payment.yaml, CreateTransferRequest).
key=$(cat /proc/sys/kernel/random/uuid)
body=$(jq -n --arg sn "$SOURCE_ACCOUNT_NUMBER" --arg ss "$SOURCE_SHEBA" \
  --arg dn "$DEST_ACCOUNT_NUMBER" --arg ds "$DEST_SHEBA" --argjson amount "$AMOUNT" \
  '{source_account_number:$sn, source_sheba:$ss, dest_account_number:$dn, destination_sheba:$ds,
    amount:$amount, currency:"IRR", description:"staging smoke test M7"}')
resp=$(curl -sS -m 15 -w '\n%{http_code}' -X POST "http://localhost:8083/api/v1/transfers" \
  -H "Content-Type: application/json" -H "Authorization: Bearer ${token}" \
  -H "Idempotency-Key: ${key}" -d "$body") || m7_fail "S3 did not answer POST /transfers"
code=$(echo "$resp" | tail -1)
resp=$(echo "$resp" | sed '$d')
echo "M7 create: HTTP $code $resp"
case "$code" in 200|201|202) ;; *) m7_fail "S3 refused the transfer (HTTP $code)" ;; esac
id=$(echo "$resp" | jq -r '.id // empty')
[ -n "$id" ] || m7_fail "S3 answer has no transfer id"

# 3. The saga is asynchronous: poll until a final status.
status=""
for i in $(seq 1 30); do
  status=$(curl -sS -m 5 "http://localhost:8083/api/v1/transfers/${id}" \
    -H "Authorization: Bearer ${token}" | jq -r '.status // empty' 2>/dev/null || true)
  case "$status" in
    COMPLETED) echo "M7 OK: transfer $id COMPLETED"; exit 0 ;;
    FAILED|REJECTED|REVERSED|CANCELLED) break ;;
  esac
  sleep 2
done
m7_fail "transfer $id ended in status '${status:-unknown}' (expected COMPLETED); see staging-logs"
