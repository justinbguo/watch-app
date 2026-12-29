#!/usr/bin/env bash
set -euo pipefail

# One-command staging deployment for TimeBox Supabase backend.
# Reads environment variables from .env.staging (or the path passed as $1).
# Never runs against production unless explicitly pointed there.

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT_DIR"

ENV_FILE="${1:-.env.staging}"
if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

require_var() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    echo "error: missing required variable $name (set it in $ENV_FILE or environment)" >&2
    exit 1
  fi
}

require_var SUPABASE_PROJECT_REF

echo "==> 1. Linking Supabase project $SUPABASE_PROJECT_REF"
if [[ -n "${SUPABASE_DB_PASSWORD:-}" ]]; then
  supabase link --project-ref "$SUPABASE_PROJECT_REF" --password "$SUPABASE_DB_PASSWORD"
else
  supabase link --project-ref "$SUPABASE_PROJECT_REF"
fi

echo "==> 2. Pushing SQL migrations"
supabase db push

echo "==> 3. Seeding watch_catalog, catalog_price_history, and bundled market prices (idempotent)"
if [[ -n "${SUPABASE_DB_URL:-}" ]]; then
  psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/seed.sql
else
  supabase db query --linked -f supabase/seed.sql
fi

echo "==> 4. Syncing Edge Function secrets"
SECRET_ARGS=(
  "AI_SCAN_MODEL=${AI_SCAN_MODEL:-gpt-6.1-terra}"
  "AI_SCAN_SECOND_MODEL=${AI_SCAN_SECOND_MODEL:-gpt-6-luna}"
  "AI_TIMEOUT_MS=${AI_TIMEOUT_MS:-15000}"
  "AI_ARTWORK_MODEL=${AI_ARTWORK_MODEL:-gpt-image-2.5-sunburst}"
  "AI_ARTWORK_QUALITY=${AI_ARTWORK_QUALITY:-low}"
  "AI_ARTWORK_DAILY_LIMIT=${AI_ARTWORK_DAILY_LIMIT:-5}"
  "AI_PRICE_MODEL=${AI_PRICE_MODEL:-gpt-6-luna}"
  "AI_PRICE_DAILY_LIMIT=${AI_PRICE_DAILY_LIMIT:-10}"
)
[[ -n "${OPENAI_API_KEY:-}" ]] && SECRET_ARGS+=("OPENAI_API_KEY=$OPENAI_API_KEY")
[[ -n "${SUPERWALL_WEBHOOK_SECRET:-}" ]] && SECRET_ARGS+=("SUPERWALL_WEBHOOK_SECRET=$SUPERWALL_WEBHOOK_SECRET")
[[ -n "${EBAY_VERIFICATION_TOKEN:-}" ]] && SECRET_ARGS+=("EBAY_VERIFICATION_TOKEN=$EBAY_VERIFICATION_TOKEN")
supabase secrets set "${SECRET_ARGS[@]}"

echo "==> 5. Deploying all Edge Functions"
supabase functions deploy health --no-verify-jwt
supabase functions deploy superwall-webhook --no-verify-jwt
supabase functions deploy ebay-account-deletion --no-verify-jwt
supabase functions deploy me-entitlements
supabase functions deploy create-upload-url
supabase functions deploy identify-watch
supabase functions deploy watch-artwork
supabase functions deploy delete-account
supabase functions deploy watch-price

echo "==> 6. Verifying live health endpoint"
HEALTH_URL="https://${SUPABASE_PROJECT_REF}.supabase.co/functions/v1/health"
HEALTH_JSON="$(curl -fsS "$HEALTH_URL")"
echo "$HEALTH_JSON"
echo "$HEALTH_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d.get("status") == "ok", d
assert int(d.get("catalog_count", 0)) >= 42, d
'

echo "Staging backend deployed and verified at https://${SUPABASE_PROJECT_REF}.supabase.co"
