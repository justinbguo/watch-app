#!/usr/bin/env bash
# Run WatchAppUITests on an iPhone simulator and export screenshots.
# Needs full permissions: the sandbox blocks CoreSimulator.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
RUN_ID="$(date +%Y%m%d-%H%M%S)"
OUT="${WATCH_VERIFY_OUT:-/tmp/watch-app-verify}/$RUN_ID"
PROJECT="$ROOT/apps/ios/WatchApp.xcodeproj"

pick_simulator() {
  local requested="${WATCH_SIM:-}"
  local line=""
  if [ -n "$requested" ]; then
    line="$(xcrun simctl list devices available | grep -F "$requested (" | head -1 || true)"
  fi
  if [ -z "$line" ]; then
    line="$(xcrun simctl list devices available | grep -E 'iPhone' | grep -v 'unavailable' | head -1 || true)"
  fi
  if [ -z "$line" ]; then
    echo "No available iPhone Simulator found. Install a runtime or set WATCH_SIM." >&2
    exit 2
  fi
  DEVICE="$(printf '%s\n' "$line" | sed -E 's/^[[:space:]]*(.*)[[:space:]]+\(([0-9A-F-]{36})\).*/\1/')"
  UDID="$(printf '%s\n' "$line" | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')"
}

# Doctor
command -v xcodebuild >/dev/null || { echo "xcodebuild not found" >&2; exit 2; }
pick_simulator
if [ -z "${UDID:-}" ] || [ "$UDID" = "$DEVICE" ]; then
  echo "Could not parse a simulator UDID." >&2
  exit 2
fi

mkdir -p "$OUT"
WAS_BOOTED="$(xcrun simctl list devices | grep -F "$UDID" | grep -c Booted || true)"

# Drive
status=0
xcodebuild test \
  -project "$PROJECT" \
  -scheme WatchApp \
  -destination "platform=iOS Simulator,id=$UDID" \
  -only-testing:WatchAppUITests \
  -resultBundlePath "$OUT/run.xcresult" \
  > "$OUT/xcodebuild.log" 2>&1 || status=$?

# Evidence
xcrun xcresulttool export attachments \
  --path "$OUT/run.xcresult" \
  --output-path "$OUT/screens" >/dev/null

{
  echo "device: $DEVICE ($UDID)"
  echo "exit: $status"
  grep -E "Executed [0-9]+ tests?, with|\*\* TEST (SUCCEEDED|FAILED) \*\*" "$OUT/xcodebuild.log" | tail -2
  echo "screens: $OUT/screens"
} | tee "$OUT/summary.txt"

# Cleanup: shut down only a simulator this run booted. Evidence stays.
if [ "$WAS_BOOTED" = "0" ]; then
  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
fi

exit "$status"
