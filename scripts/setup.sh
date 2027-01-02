#!/usr/bin/env bash
# Prepare one checkout without installing new tools or copying another checkout's secrets.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

need() {
  command -v "$1" >/dev/null 2>&1 || { echo "Missing prerequisite: $1. See docs/development.md." >&2; exit 1; }
}

case "${1:-ios}" in
  ios)
    need xcodebuild
    need xcodegen
    need python3
    ./apps/ios/scripts/generate-project.sh
    echo "iOS ready. Open apps/ios/WatchApp.xcodeproj; local fixtures need no keys."
    ;;
  backend)
    need python3
    need deno
    need supabase
    need docker
    if [[ ! -e .env ]]; then cp -n .env.example .env; fi
    echo "Backend prerequisites found. Existing .env preserved. Run make backend-start when ready."
    ;;
  admin)
    need node
    need npm
    if [[ ! -e apps/admin/.env.local ]]; then cp -n apps/admin/.env.example apps/admin/.env.local; fi
    (cd apps/admin && npm ci)
    echo "Admin ready. Configure its local public URL/key, then run npm run dev in apps/admin."
    ;;
  *) echo "Usage: $0 [ios|backend|admin]" >&2; exit 2 ;;
esac
