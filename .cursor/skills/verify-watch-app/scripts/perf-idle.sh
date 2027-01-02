#!/usr/bin/env bash
# What the app does while nobody touches it, connected to a local Supabase. An idle app should do almost nothing.
#   perf-idle.sh <WatchApp.app> <local supabase dir> [runs] [seconds]
# Build the app with -configuration Release first. Needs full permissions: the sandbox blocks CoreSimulator.
# Prints per run: feed syncs, all requests, failed requests, app CPU seconds, analytics events saved, store size.
set -euo pipefail

APP="${1:?path to a simulator WatchApp.app}"
SUPABASE_DIR="${2:?folder of a running local Supabase}"
RUNS="${3:-5}"
SECONDS_IDLE="${4:-60}"
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# A database reset or another simulator journey would invalidate this sample.
if ! python3 "$ROOT/scripts/with-backend-lock.py" --check-held; then
  exec python3 "$ROOT/scripts/with-backend-lock.py" bash "$0" "$@"
fi
. "$(dirname "$0")/verify-lock.sh"
BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")"
UDID="${WATCH_SIM_UDID:-$(xcrun simctl list devices available | grep -E 'iPhone' | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')}"

ENV_OUT="$(cd "$SUPABASE_DIR" && supabase status -o env 2>/dev/null)"
value() { printf '%s\n' "$ENV_OUT" | awk -F= -v k="$1" '$1==k{sub(/^[^=]*=/,""); gsub(/"/,""); print}'; }
API_URL="$(value API_URL)"
ANON_KEY="$(value ANON_KEY)"
case "$API_URL" in http://127.0.0.1:*|http://localhost:*) ;; *) echo "error: $API_URL is not local" >&2; exit 1 ;; esac
KONG="supabase_kong_$(awk -F'"' '/^project_id/{print $2}' "$SUPABASE_DIR/supabase/config.toml")"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" >/dev/null
cpu() { ps -o time= -p "$1" | awk -F: '{s=0; for(i=1;i<=NF;i++) s=s*60+$i; print s}'; }

printf 'run syncs requests failed cpu_s events store_kb\n'
for run in $(seq 1 "$RUNS"); do
  xcrun simctl uninstall "$UDID" "$BUNDLE" 2>/dev/null || true
  xcrun simctl install "$UDID" "$APP"
  # The first launch saves 12 watches. The second one reads them back and connects.
  xcrun simctl launch "$UDID" "$BUNDLE" -UITestMode -UITestSkipOnboarding -UITestCollectionCount 12 >/dev/null
  sleep 6
  xcrun simctl terminate "$UDID" "$BUNDLE"
  PID="$(SIMCTL_CHILD_SUPABASE_URL="$API_URL" SIMCTL_CHILD_SUPABASE_ANON_KEY="$ANON_KEY" \
    xcrun simctl launch "$UDID" "$BUNDLE" -UITestSkipOnboarding | awk '{print $NF}')"
  sleep 25 # Splash and the first sync.
  FROM="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  CPU_FROM="$(cpu "$PID")"
  sleep "$SECONDS_IDLE"
  CPU_TO="$(cpu "$PID")"
  LOG="$(docker logs --since "$FROM" "$KONG" 2>&1 | grep -E '"(GET|POST|PATCH|DELETE) ' || true)"
  count() { printf '%s\n' "$LOG" | grep -cE "$1" || true; }
  STORE="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/Library/Application Support/WatchApp/store.json"
  EVENTS="$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))["events"]))' "$STORE")"
  printf '%s %s %s %s %s %s %s\n' "$run" "$(count 'rpc/get_feed')" "$(count 'HTTP/')" "$(count 'HTTP/[0-9.]+" [45]')" \
    "$(awk "BEGIN{print $CPU_TO-$CPU_FROM}")" "$EVENTS" "$(( $(stat -f %z "$STORE") / 1024 ))"
  xcrun simctl terminate "$UDID" "$BUNDLE"
done
