#!/usr/bin/env bash
# Run all pgTAP SQL tests against the running local Supabase Postgres container.
set -euo pipefail

CONTAINER="${SUPABASE_DB_CONTAINER:-supabase_db_watch-app}"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if ! python3 "$REPO_ROOT/scripts/with-backend-lock.py" --check-held; then
  exec python3 "$REPO_ROOT/scripts/with-backend-lock.py" bash "$0" "$@"
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; then
  echo "Postgres container '$CONTAINER' is not running. Start local Supabase first." >&2
  exit 1
fi

if command -v deno >/dev/null; then
  (cd "$REPO_ROOT/supabase/functions" && deno run --allow-read ../scripts/model-seed.ts --check ../migrations/0006_model_first_scan.sql)
fi

docker exec -i "$CONTAINER" psql -U postgres -d postgres -v ON_ERROR_STOP=1 -q \
  -c "create extension if not exists pgtap with schema extensions;"

failed=0
for test_file in "$REPO_ROOT"/supabase/tests/*.sql; do
  echo "=== $test_file ==="
  output="$(docker exec -i "$CONTAINER" psql -U postgres -d postgres -v ON_ERROR_STOP=1 -t -A < "$test_file")"
  printf '%s\n' "$output"
  if printf '%s\n' "$output" | grep -qE '^(not ok |# Looks like you )'; then
    failed=1
  fi
done

if [ "$failed" -ne 0 ]; then
  echo "FAILED: one or more pgTAP assertions failed." >&2
  exit 1
fi

echo "ALL PGTAP TESTS PASSED."
