#!/usr/bin/env bash
# The lock covers reset, seed replay and both suites as one operation.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if ! python3 scripts/with-backend-lock.py --check-held; then
  exec python3 scripts/with-backend-lock.py bash "$ROOT/scripts/check-local-backend.sh" "$@"
fi

echo "Resetting the LOCAL Supabase database for this checkout's migrations."
# Supabase CLI 3.x targets local by default; never pass --remote here.
supabase db reset
# Use the container rather than printing or persisting a connection string.
docker exec -i "${SUPABASE_DB_CONTAINER:-supabase_db_watch-app}" \
  psql -U postgres -d postgres -v ON_ERROR_STOP=1 < supabase/seed.sql
./supabase/scripts/verify-db.sh
./supabase/scripts/verify-functions.sh
