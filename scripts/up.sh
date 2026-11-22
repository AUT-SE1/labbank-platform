#!/usr/bin/env bash
# Bring staging to the state written in versions.env.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/lib.sh
[ -f .env ] || { echo ".env is missing (copy .env.example, or STAGING_ENV on staging)"; exit 1; }
bash scripts/check-versions.sh
if [ -z "$(deployed)" ]; then
  echo "nothing to start"
  exit 0
fi
echo "starting: $(deployed)"
compose pull --quiet
compose up -d --remove-orphans
compose ps
