#!/usr/bin/env bash
# Main-thread load while photo identification waits for its answer, on a scripted 9 s scan. No server and no network.
#   perf-reel.sh <derived data dir> [runs] [out dir]
# Build first: xcodebuild build-for-testing -derivedDataPath <dir>. The scripted scan needs a Debug build.
# Prints per run: main-thread busy ms, total ms, busy percent.
set -euo pipefail

DD="${1:?derived data dir}"
RUNS="${2:-3}"
OUT="${3:-/tmp/perf-reel}"
. "$(dirname "$0")/verify-lock.sh"
UDID="${WATCH_SIM_UDID:-$(xcrun simctl list devices available | grep -E 'iPhone' | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')}"
XCTESTRUN="$(ls "$DD"/Build/Products/*.xctestrun | head -1)"

mkdir -p "$OUT"
printf 'run busy_ms total_ms busy_pct\n'
for run in $(seq 1 "$RUNS"); do
  LOG="$OUT/test-$run.log"
  : > "$LOG"
  TEST_RUNNER_PERF_REEL=1 xcodebuild test-without-building -xctestrun "$XCTESTRUN" \
    -destination "platform=iOS Simulator,id=$UDID" \
    -only-testing:WatchAppUITests/WatchAppUITests/testReelDrive > "$LOG" 2>&1 &
  TEST=$!
  until grep -q 'Tap "add-watch-shutter"' "$LOG" || ! kill -0 "$TEST" 2>/dev/null; do sleep 0.2; done
  # Skips the camera leaving, then covers only the wait.
  sleep 3
  sample "$(pgrep -f 'WatchApp.app/WatchApp' | tail -1)" 5 1 -file "$OUT/sample-$run.txt" >/dev/null 2>&1 || true
  wait "$TEST" || { echo "run $run failed, see $LOG" >&2; exit 1; }
  echo "$run $(python3 "$(dirname "$0")/perf-busy.py" "$OUT/sample-$run.txt")"
done
