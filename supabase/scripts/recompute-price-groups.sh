#!/usr/bin/env bash
# Recompute price_group_id and distinguishing_traits on a local database.
# Never point this at a hosted project.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT_DIR"
DB_URL="${SUPABASE_DB_URL:-$(supabase status -o env | awk -F= '/^DB_URL=/{gsub(/^"|"$/,"",$2); print $2}')}"
if [[ -z "$DB_URL" ]]; then
  echo "error: local Supabase is not running" >&2
  exit 1
fi
if [[ "$DB_URL" == *"supabase.co"* ]]; then
  echo "error: refusing to run against a hosted database" >&2
  exit 1
fi
psql "$DB_URL" -v ON_ERROR_STOP=1 -c "select public.recompute_price_groups();"
