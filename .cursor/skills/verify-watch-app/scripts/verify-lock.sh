# Source this before xcodebuild. One verification runs at a time on this Mac.
# The kernel drops the lock when the script and its xcodebuild exit, even after a kill.
exec 9>"/tmp/watch-app-verify.lock"
if ! lockf -s -t 0 9; then
  echo "Another verification is running. Waiting for it to finish." >&2
  lockf 9
fi
