#!/usr/bin/env bash
# Thin entry points: keep component-specific verification in its existing harness.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

case "${1:-ios}" in
  ios)
    exec .cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only WatchAppTests
    ;;
  ui)
    exec .cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --base "${BASE:-origin/main}"
    ;;
  backend)
    (cd supabase/functions && deno check */index.ts _shared && deno test --allow-env _shared)
    (cd tools/scan-lab && deno task test)
    deno test --allow-read --allow-run=deno --allow-env supabase/scripts/import-catalog.test.ts
    ;;
  db)
    exec python3 scripts/with-backend-lock.py bash scripts/check-local-backend.sh
    ;;
  admin)
    cd apps/admin
    npm run lint
    npm run typecheck
    npm test
    ;;
  workflow)
    for script in scripts/*.sh supabase/scripts/verify-db.sh supabase/scripts/verify-functions.sh .cursor/skills/verify-watch-app/scripts/*.sh; do
      bash -n "$script"
    done
    python3 -B -m unittest discover -s scripts/tests -p 'test_*.py' -v
    ;;
  *) echo "Usage: $0 [ios|ui|backend|db|admin|workflow]" >&2; exit 2 ;;
esac
