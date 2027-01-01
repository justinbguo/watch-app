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

# Without --remote, `db push` changes the local database.
REMOTE="--remote=$SUPABASE_PROJECT_REF"
STORED="$(supabase secrets list "$REMOTE")"
is_stored() { grep -qw -- "$1" <<<"$STORED"; }
is_known() { [[ -n "${!1:-}" ]] || is_stored "$1"; }

# Checked before anything changes. A missing key would not stop the deploy, only the scans.
KEYS=(OPENAI_API_KEY EBAY_CLIENT_ID EBAY_CLIENT_SECRET)
# Default fallback is google/gemini-4-hydrogen on OpenRouter.
FALLBACK="${AI_SCAN_FALLBACK_MODEL:-google/gemini-4-hydrogen}"
[[ "${AI_SCAN_MODEL:-}$FALLBACK" == */* ]] && KEYS+=(OPENROUTER_API_KEY)
for name in "${KEYS[@]}"; do
  is_known "$name" || { echo "error: $name is not in $ENV_FILE and not on the project" >&2; exit 1; }
done

echo "==> 2. Pushing SQL migrations"
supabase db push "$REMOTE" --yes

echo "==> 3. Seeding watch_catalog, catalog_price_history, and bundled market prices (idempotent)"
if [[ -n "${SUPABASE_DB_URL:-}" ]]; then
  psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/seed.sql
else
  supabase db query "$REMOTE" --yes -f supabase/seed.sql
fi

echo "==> 3b. Raising test scan limits (staging only)"
if [[ -n "${SUPABASE_DB_URL:-}" ]]; then
  psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -f supabase/scripts/staging-scan-limit.sql
else
  supabase db query "$REMOTE" --yes -f supabase/scripts/staging-scan-limit.sql
fi

echo "==> 4. Syncing Edge Function secrets"
SECRET_ARGS=()
for name in OPENAI_API_KEY OPENROUTER_API_KEY GOOGLE_VISION_API_KEY EBAY_CLIENT_ID EBAY_CLIENT_SECRET EBAY_VERIFICATION_TOKEN SUPERWALL_WEBHOOK_SECRET; do
  if [[ -n "${!name:-}" ]]; then SECRET_ARGS+=("$name=${!name}"); fi
done
# The defaults live in _shared/ai.ts. A setting left empty here is removed, so an old value cannot override them.
OLD_SETTINGS=()
for name in SCAN_KEEP_FAILED_PHOTOS AI_SCAN_MODEL AI_SCAN_FALLBACK_MODEL AI_TIMEOUT_MS AI_ARTWORK_MODEL AI_ARTWORK_QUALITY AI_ARTWORK_DAILY_LIMIT AI_PRICE_MODEL AI_PRICE_DAILY_LIMIT; do
  if [[ -n "${!name:-}" ]]; then
    SECRET_ARGS+=("$name=${!name}")
    echo "    $name=${!name} replaces the default"
  elif is_stored "$name"; then
    OLD_SETTINGS+=("$name")
  fi
done
if is_stored AI_SCAN_SECOND_MODEL; then OLD_SETTINGS+=(AI_SCAN_SECOND_MODEL); fi
if (( ${#SECRET_ARGS[@]} )); then supabase secrets set "$REMOTE" --yes "${SECRET_ARGS[@]}"; fi
if (( ${#OLD_SETTINGS[@]} )); then supabase secrets unset "$REMOTE" --yes "${OLD_SETTINGS[@]}"; fi

echo "==> 5. Deploying all Edge Functions"
supabase functions deploy health "$REMOTE" --yes --no-verify-jwt
supabase functions deploy superwall-webhook "$REMOTE" --yes --no-verify-jwt
supabase functions deploy ebay-account-deletion "$REMOTE" --yes --no-verify-jwt
supabase functions deploy me-entitlements "$REMOTE" --yes
supabase functions deploy create-upload-url "$REMOTE" --yes
supabase functions deploy identify-watch "$REMOTE" --yes
supabase functions deploy watch-artwork "$REMOTE" --yes
supabase functions deploy delete-account "$REMOTE" --yes
supabase functions deploy retire-guest-account "$REMOTE" --yes
supabase functions deploy watch-price "$REMOTE" --yes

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
