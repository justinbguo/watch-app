#!/usr/bin/env bash
# Share Collection mockups, rendered by the shipping poster view.
#   share-mockups.sh            export posters for 1-15 watches plus a contact sheet
#   share-mockups.sh --studio   also screenshot the share screen in the simulator
#   share-mockups.sh --open 9   open the app in the simulator with 9 watches
# --open resets the app's local data in that simulator.
# Needs full permissions: the sandbox blocks CoreSimulator.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
PROJECT="$ROOT/apps/ios/WatchApp.xcodeproj"
OUT="${WATCH_VERIFY_OUT:-/tmp/watch-app-verify}/share-$(date +%Y%m%d-%H%M%S)"
STUDIO=0
COUNT=""
case "${1:-}" in
  "") ;;
  --studio) STUDIO=1 ;;
  --open)
    COUNT="${2:-}"
    [[ "$COUNT" =~ ^[1-9][0-9]*$ ]] || { echo "--open needs a watch count, for example --open 9" >&2; exit 2; }
    ;;
  *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

DEVICES="$(xcrun simctl list devices available | grep iPhone || true)"
LINE="$(grep -F "${WATCH_SIM:-iPhone} (" <<< "$DEVICES" | head -1 || true)"
[ -n "$LINE" ] || LINE="$(head -1 <<< "$DEVICES")"
UDID="$(sed -nE 's/.*\(([0-9A-F-]{36})\).*/\1/p' <<< "$LINE")"
[ -n "$UDID" ] || { echo "No available iPhone Simulator found." >&2; exit 2; }
mkdir -p "$OUT"
. "$(dirname "$0")/verify-lock.sh"

if [ -n "$COUNT" ]; then
  xcodebuild build -project "$PROJECT" -scheme WatchApp \
    -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "${TMPDIR:-/tmp}/watch-share-build" \
    > "$OUT/xcodebuild.log" 2>&1 || { tail -30 "$OUT/xcodebuild.log" >&2; exit 1; }
  APP="${TMPDIR:-/tmp}/watch-share-build/Build/Products/Debug-iphonesimulator/WatchApp.app"
  BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")"
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  open -a Simulator
  xcrun simctl install "$UDID" "$APP"
  xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" \
    -UITestMode -UITestSkipOnboarding -UITestCollectionCount "$COUNT"
  echo "Opened with $COUNT watches. Tap Share."
  exit 0
fi

ONLY=("-only-testing:WatchAppTests/CollectionShareRendererTests")
[ "$STUDIO" = "0" ] || ONLY+=("-only-testing:WatchAppUITests/WatchAppUITests/testShareStudioFitsEveryHeroLayout")
status=0
TEST_RUNNER_SHARE_MOCKUPS=1 xcodebuild test -project "$PROJECT" -scheme WatchApp \
  -destination "platform=iOS Simulator,id=$UDID" "${ONLY[@]}" \
  -resultBundlePath "$OUT/run.xcresult" > "$OUT/xcodebuild.log" 2>&1 || status=$?
[ -d "$OUT/run.xcresult" ] || { tail -30 "$OUT/xcodebuild.log" >&2; exit 1; }
xcrun xcresulttool export attachments --path "$OUT/run.xcresult" --output-path "$OUT/raw" >/dev/null
python3 - "$OUT" <<'PY'
import json, pathlib, re, shutil, sys
out = pathlib.Path(sys.argv[1])
for test in json.loads((out / "raw/manifest.json").read_text()):
    for item in test["attachments"]:
        match = re.match(r"(share-(?:studio-)?(?:\d\d|contact-sheet))_", item["suggestedHumanReadableName"])
        if match:
            source = out / "raw" / item["exportedFileName"]
            shutil.copy(source, out / (match[1] + source.suffix))
PY
grep -E "error:|Executed [0-9]+ tests?|\*\* TEST" "$OUT/xcodebuild.log" || true
echo "Mockups: $OUT"
[ ! -f "$OUT/share-contact-sheet.png" ] || open "$OUT/share-contact-sheet.png"
exit "$status"
