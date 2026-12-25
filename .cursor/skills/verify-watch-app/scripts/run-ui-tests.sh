#!/usr/bin/env bash
# Run the UI journeys a change can affect, plus WatchAppTests, and export screenshots.
#   run-ui-tests.sh              uncommitted changes
#   run-ui-tests.sh --base main  everything since the merge base with main
#   run-ui-tests.sh --all        every journey
#   run-ui-tests.sh --only NAME  one journey or test target; repeat for more
#   --list                       print the selection without running it
#   --keep                       leave the simulator booted for the next run
# Runs from every worktree share one lock, so they queue instead of competing.
# Needs full permissions: the sandbox blocks CoreSimulator.
set -euo pipefail

ALL=0
LIST=0
KEEP=0
PICKED=""
BASE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --all) ALL=1 ;;
    --only)
      NAME="${2:?--only needs a journey or test target}"
      case "$NAME" in
        test*) NAME="WatchAppUITests/WatchAppUITests/$NAME" ;;
        WatchAppTests*|WatchAppUITests*) ;;
        *) echo "Unknown test: $NAME" >&2; exit 2 ;;
      esac
      PICKED="${PICKED:+$PICKED
}$NAME"
      shift ;;
    --keep) KEEP=1 ;;
    --list) LIST=1 ;;
    --base) BASE="${2:?--base needs a git ref}"; shift ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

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

# Select
if [ -n "$PICKED" ]; then
  TARGETS="$PICKED"
elif [ "$ALL" = "1" ]; then
  TARGETS="WatchAppTests
WatchAppUITests"
else
  TARGETS="$(python3 "$(dirname "$0")/affected-tests.py" ${BASE:+--base "$BASE"})"
fi
if [ "$LIST" = "1" ]; then
  printf '%s\n' "$TARGETS"
  exit 0
fi
if [ -z "$TARGETS" ]; then
  echo "No app changes to verify. Use --base <ref> for committed work or --all for every journey."
  exit 0
fi
ONLY=()
while IFS= read -r target; do
  ONLY+=("-only-testing:$target")
done <<< "$TARGETS"

# Doctor
command -v xcodebuild >/dev/null || { echo "xcodebuild not found" >&2; exit 2; }
pick_simulator
if [ -z "${UDID:-}" ] || [ "$UDID" = "$DEVICE" ]; then
  echo "Could not parse a simulator UDID." >&2
  exit 2
fi

mkdir -p "$OUT"
. "$(dirname "$0")/verify-lock.sh"
WAS_BOOTED="$(xcrun simctl list devices | grep -F "$UDID" | grep -c Booted || true)"

# Drive
status=0
xcodebuild test \
  -project "$PROJECT" \
  -scheme WatchApp \
  -destination "platform=iOS Simulator,id=$UDID" \
  "${ONLY[@]}" \
  -resultBundlePath "$OUT/run.xcresult" \
  > "$OUT/xcodebuild.log" 2>&1 || status=$?

# Evidence
xcrun xcresulttool export attachments \
  --path "$OUT/run.xcresult" \
  --output-path "$OUT/screens" >/dev/null

{
  echo "device: $DEVICE ($UDID)"
  echo "exit: $status"
  echo "targets:"
  printf '  %s\n' "${ONLY[@]#-only-testing:}"
  grep -E "Executed [0-9]+ tests?, with|\*\* TEST (SUCCEEDED|FAILED) \*\*" "$OUT/xcodebuild.log" | tail -2
  echo "screens: $OUT/screens"
} | tee "$OUT/summary.txt"

# Cleanup: shut down only a simulator this run booted. Evidence stays.
if [ "$WAS_BOOTED" = "0" ] && [ "$KEEP" = "0" ]; then
  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
fi

exit "$status"
