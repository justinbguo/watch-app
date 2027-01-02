#!/usr/bin/env bash
# Main-thread load while a test taps every tab and scrolls it, connected to a local Supabase.
#   perf-drive.sh <derived data dir> <local supabase dir> [runs] [out dir]
# Build first: xcodebuild build-for-testing -configuration Release ENABLE_TESTABILITY=YES -derivedDataPath <dir>
# Prints per run: main-thread busy ms, total ms, busy percent. The full call trees stay in the out dir.
set -euo pipefail

DD="${1:?derived data dir}"
SUPABASE_DIR="${2:?folder of a running local Supabase}"
RUNS="${3:-5}"
OUT="${4:-/tmp/perf-drive}"
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# Always acquire backend before simulator when an operation needs both.
if ! python3 "$ROOT/scripts/with-backend-lock.py" --check-held; then
  exec python3 "$ROOT/scripts/with-backend-lock.py" bash "$0" "$@"
fi
. "$(dirname "$0")/verify-lock.sh"
UDID="${WATCH_SIM_UDID:-$(xcrun simctl list devices available | grep -E 'iPhone' | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')}"
XCTESTRUN="$(ls "$DD"/Build/Products/*.xctestrun | head -1)"

ENV_OUT="$(cd "$SUPABASE_DIR" && supabase status -o env 2>/dev/null)"
value() { printf '%s\n' "$ENV_OUT" | awk -F= -v k="$1" '$1==k{sub(/^[^=]*=/,""); gsub(/"/,""); print}'; }
API_URL="$(value API_URL)"
case "$API_URL" in http://127.0.0.1:*|http://localhost:*) ;; *) echo "error: $API_URL is not local" >&2; exit 1 ;; esac

mkdir -p "$OUT"
printf 'run busy_ms total_ms busy_pct\n'
for run in $(seq 1 "$RUNS"); do
  LOG="$OUT/test-$run.log"
  : > "$LOG"
  TEST_RUNNER_PERF_SUPABASE_URL="$API_URL" TEST_RUNNER_PERF_SUPABASE_ANON_KEY="$(value ANON_KEY)" \
    xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "platform=iOS Simulator,id=$UDID" \
    -only-testing:WatchAppUITests/WatchAppUITests/testSpeedDrive > "$LOG" 2>&1 &
  TEST=$!
  # The first tab tap marks the start of the drive.
  until grep -q 'Tap "tab-wishlist"' "$LOG" || ! kill -0 "$TEST" 2>/dev/null; do sleep 0.2; done
  PID="$(pgrep -f 'WatchApp.app/WatchApp' | tail -1)"
  sample "$PID" 25 1 -file "$OUT/sample-$run.txt" >/dev/null 2>&1 || true
  wait "$TEST" || { echo "run $run failed, see $LOG" >&2; exit 1; }
  echo "$run $(python3 "$(dirname "$0")/perf-busy.py" "$OUT/sample-$run.txt")"
done
