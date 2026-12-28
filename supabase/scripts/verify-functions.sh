#!/usr/bin/env bash
set -euo pipefail

# Live HTTP integration test suite for TimeBox Edge Functions against local Supabase.
# Exercises real GoTrue JWT auth, PostgREST, Storage, Postgres 17, and Deno Edge Runtime.

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT_DIR"

ENV_OUTPUT="$(supabase status -o env 2>/dev/null || true)"
API_URL="$(printf '%s\n' "$ENV_OUTPUT" | awk -F= '/^API_URL=/{gsub(/^"|"$/,"",$2); print $2}')"
ANON_KEY="$(printf '%s\n' "$ENV_OUTPUT" | awk -F= '/^ANON_KEY=/{gsub(/^"|"$/,"",$2); print $2}')"
SERVICE_ROLE_KEY="$(printf '%s\n' "$ENV_OUTPUT" | awk -F= '/^SERVICE_ROLE_KEY=/{gsub(/^"|"$/,"",$2); print $2}')"

if [[ -z "$API_URL" || -z "$ANON_KEY" || -z "$SERVICE_ROLE_KEY" ]]; then
  echo "error: local Supabase is not running. Start it with: supabase start" >&2
  exit 1
fi

TEST_WEBHOOK_SECRET="whsec_$(printf 'timebox-local-integration-secret' | base64 | tr -d '\n')"
ENV_FILE="$(mktemp)"
SERVE_LOG="$(mktemp)"
SERVE_PID=""

cleanup() {
  if [[ -n "$SERVE_PID" ]]; then
    kill "$SERVE_PID" >/dev/null 2>&1 || true
    wait "$SERVE_PID" >/dev/null 2>&1 || true
  fi
  rm -f "$ENV_FILE" "$SERVE_LOG"
}
trap cleanup EXIT

cat >"$ENV_FILE" <<EOF
SUPERWALL_WEBHOOK_SECRET=$TEST_WEBHOOK_SECRET
AI_ALLOW_CATALOG_FALLBACK=true
MARKET_PRICING_PROVIDER=seed
MARKET_PRICING_ALLOW_SEED_FALLBACK=true
EOF

supabase functions serve --no-verify-jwt --env-file "$ENV_FILE" >"$SERVE_LOG" 2>&1 &
SERVE_PID=$!

# Wait for Edge Runtime health endpoint to respond.
for _ in $(seq 1 40); do
  if curl -fsS "$API_URL/functions/v1/health" >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

echo "==> 1. GET /functions/v1/health"
HEALTH_JSON="$(curl -fsS "$API_URL/functions/v1/health")"
echo "$HEALTH_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["status"] == "ok", d
assert d["catalog_count"] >= 40, d
'

echo "==> 2. Create anonymous auth user via GoTrue"
AUTH_JSON="$(curl -fsS -X POST "$API_URL/auth/v1/signup" \
  -H "apikey: $ANON_KEY" \
  -H "Content-Type: application/json" \
  -d '{}')"
ACCESS_TOKEN="$(printf '%s' "$AUTH_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["access_token"])')"
USER_ID="$(printf '%s' "$AUTH_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["user"]["id"])')"

echo "==> 3. GET /functions/v1/me-entitlements (unauthenticated must 401, authenticated must 200 free)"
UNAUTH_CODE="$(curl -s -o /dev/null -w '%{http_code}' "$API_URL/functions/v1/me-entitlements")"
[[ "$UNAUTH_CODE" == "401" ]] || { echo "expected 401, got $UNAUTH_CODE" >&2; exit 1; }

ENT_JSON="$(curl -fsS "$API_URL/functions/v1/me-entitlements" \
  -H "Authorization: Bearer $ACCESS_TOKEN")"
echo "$ENT_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["tier"] == "free", d
assert d["watch_limit"] == 3, d
assert d["ai_scans_limit_24h"] == 5, d
'

echo "==> 4. POST /functions/v1/create-upload-url (valid watch-photos, feed-photos, oversized rejection)"
UPLOAD_JSON="$(curl -fsS -X POST "$API_URL/functions/v1/create-upload-url" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"bucket":"watch-photos","content_type":"image/jpeg","byte_size":2048}')"
echo "$UPLOAD_JSON" | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d['bucket'] == 'watch-photos', d
assert d['path'].startswith('$USER_ID/'), d
assert 'signed_url' in d and d['signed_url'], d
"

FEED_UPLOAD_JSON="$(curl -fsS -X POST "$API_URL/functions/v1/create-upload-url" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"bucket":"feed-photos","content_type":"image/jpeg","byte_size":4096}')"
echo "$FEED_UPLOAD_JSON" | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d['bucket'] == 'feed-photos', d
assert d['path'].startswith('$USER_ID/'), d
assert d['content_type'] == 'image/jpeg', d
"

BAD_TYPE_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API_URL/functions/v1/create-upload-url" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"bucket":"feed-photos","content_type":"image/gif","byte_size":128}')"
[[ "$BAD_TYPE_CODE" == "400" ]] || { echo "expected 400 for gif, got $BAD_TYPE_CODE" >&2; exit 1; }

BAD_UPLOAD_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API_URL/functions/v1/create-upload-url" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"bucket":"avatars","content_type":"image/jpeg","byte_size":9999999}')"
[[ "$BAD_UPLOAD_CODE" == "413" ]] || { echo "expected 413, got $BAD_UPLOAD_CODE" >&2; exit 1; }

echo "==> 5. POST /functions/v1/identify-watch (sample + base64 JPEG + forged HTML rejection)"
SAMPLE_JSON="$(curl -fsS -X POST "$API_URL/functions/v1/identify-watch" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"sample_id":"rolex-submariner-124060"}')"
echo "$SAMPLE_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["brand"] == "Rolex" and d["reference_number"] == "124060", d
assert len(d["historical_series"]) == 13, d
'

TINY_JPEG_B64="$(python3 -c 'import base64; print(base64.b64encode(bytes([0xff,0xd8,0xff,0xe0,0,16,0x4a,0x46,0x49,0x46,0,1,1,0,0,1,0,1,0,0,0xff,0xd9])).decode())')"
PHOTO_JSON="$(curl -fsS -X POST "$API_URL/functions/v1/identify-watch" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"image_base64\":\"$TINY_JPEG_B64\"}")"
echo "$PHOTO_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["provider"] == "catalog", d
assert d["model_used"] == "deterministic-dev-fallback", d
assert d["quota_remaining_24h"] == 4, d
'

BAD_IMG_B64="$(printf '<html>bad</html>' | base64 | tr -d '\n')"
BAD_IMG_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API_URL/functions/v1/identify-watch" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"image_base64\":\"$BAD_IMG_B64\"}")"
[[ "$BAD_IMG_CODE" == "400" ]] || { echo "expected 400, got $BAD_IMG_CODE" >&2; exit 1; }

echo "==> 6. POST /functions/v1/superwall-webhook (bad sig -> 401, valid Svix -> 200, retry -> duplicate, entitlement upgraded)"
WEBHOOK_PAYLOAD="$(printf '{"type":"initial_purchase","data":{"id":"evt_live_001","originalAppUserId":"%s","productId":"watchapp.standard.annual.rescue","periodType":"TRIAL","expirationAt":1900000000000,"originalTransactionId":"tx_live_001","environment":"SANDBOX"}}' "$USER_ID")"

BAD_SIG_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API_URL/functions/v1/superwall-webhook" \
  -H "Content-Type: application/json" \
  -H "svix-id: msg_bad" \
  -H "svix-timestamp: $(date +%s)" \
  -H "svix-signature: v1,invalid" \
  -d "$WEBHOOK_PAYLOAD")"
[[ "$BAD_SIG_CODE" == "401" ]] || { echo "expected 401, got $BAD_SIG_CODE" >&2; exit 1; }

SVIX_TS="$(date +%s)"
SVIX_ID="msg_live_001"
SVIX_SIG="$(python3 - "$TEST_WEBHOOK_SECRET" "$SVIX_ID" "$SVIX_TS" "$WEBHOOK_PAYLOAD" <<'PY'
import base64, hashlib, hmac, sys
secret, msg_id, ts, body = sys.argv[1:]
key = base64.b64decode(secret[len("whsec_"):])
mac = hmac.new(key, f"{msg_id}.{ts}.{body}".encode(), hashlib.sha256).digest()
print("v1," + base64.b64encode(mac).decode())
PY
)"

WH_OK="$(curl -fsS -X POST "$API_URL/functions/v1/superwall-webhook" \
  -H "Content-Type: application/json" \
  -H "svix-id: $SVIX_ID" \
  -H "svix-timestamp: $SVIX_TS" \
  -H "svix-signature: $SVIX_SIG" \
  -d "$WEBHOOK_PAYLOAD")"
echo "$WH_OK" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["status"] == "processed", d
assert d["entitlement"]["tier"] == "standard", d
assert d["entitlement"]["offer"] == "rescue", d
'

WH_DUP="$(curl -fsS -X POST "$API_URL/functions/v1/superwall-webhook" \
  -H "Content-Type: application/json" \
  -H "svix-id: $SVIX_ID" \
  -H "svix-timestamp: $SVIX_TS" \
  -H "svix-signature: $SVIX_SIG" \
  -d "$WEBHOOK_PAYLOAD")"
echo "$WH_DUP" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["status"] == "duplicate", d
'

UPGRADED_ENT="$(curl -fsS "$API_URL/functions/v1/me-entitlements" \
  -H "Authorization: Bearer $ACCESS_TOKEN")"
echo "$UPGRADED_ENT" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["tier"] == "standard" and d["offer"] == "rescue" and d["watch_limit"] is None, d
'

echo "==> 7. POST /functions/v1/market-pricing lookup (seeded Submariner curve)"
PRICE_JSON="$(curl -fsS -X POST "$API_URL/functions/v1/market-pricing" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"action":"lookup","catalog_id":"rolex-submariner-124060"}')"
echo "$PRICE_JSON" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["reference"]["id"] == "rolex-submariner-124060", d
assert d["latest"]["smoothed_usd"] is not None, d
assert len(d["series"]) >= 1, d
'

echo "==> 8. POST /functions/v1/delete-account (wrong confirm -> 400, valid DELETE -> 200 & user removed)"
BAD_DEL_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API_URL/functions/v1/delete-account" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"confirm":"nope"}')"
[[ "$BAD_DEL_CODE" == "400" ]] || { echo "expected 400, got $BAD_DEL_CODE" >&2; exit 1; }

DEL_OK="$(curl -fsS -X POST "$API_URL/functions/v1/delete-account" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"confirm":"DELETE"}')"
echo "$DEL_OK" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["deleted"] is True, d
'

AFTER_DEL_CODE="$(curl -s -o /dev/null -w '%{http_code}' "$API_URL/functions/v1/me-entitlements" \
  -H "Authorization: Bearer $ACCESS_TOKEN")"
[[ "$AFTER_DEL_CODE" == "401" ]] || { echo "expected deleted user JWT to fail with 401, got $AFTER_DEL_CODE" >&2; exit 1; }

echo "All 8 live Edge Function integration checks passed."
