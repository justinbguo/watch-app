#!/usr/bin/env bash
# Regenerate apps/ios/WatchApp.xcodeproj from project.yml.
# project.yml is the source of truth. Do not hand-edit project.pbxproj.
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$IOS_DIR"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is required to regenerate WatchApp.xcodeproj." >&2
  echo "Install it with: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate --spec project.yml
echo "Generated $IOS_DIR/WatchApp.xcodeproj from project.yml"
