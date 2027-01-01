#!/usr/bin/env bash
# Prints every step of the latest scans, newest first. Read-only.
#   scan-log.sh [count] [project ref]      no ref reads the local database
set -euo pipefail

COUNT="${1:-5}"
REF="${2:-}"
[[ "$COUNT" =~ ^[0-9]+$ ]] || { echo "usage: scan-log.sh [count] [project ref]" >&2; exit 1; }
TARGET=(--local)
if [[ -n "$REF" ]]; then TARGET=("--remote=$REF" --read-only); fi

# A scan that was never saved has no id, so its request stands in.
SQL="with recent as (
  select coalesce(scan_id::text, request_id) as scan, max(id) as last_id
  from public.scan_log group by 1 order by 2 desc limit $COUNT
)
select r.scan, l.function_name, l.step, l.status, l.latency_ms, l.detail, l.created_at
from recent r join public.scan_log l on coalesce(l.scan_id::text, l.request_id) = r.scan
order by r.last_id desc, l.id"

supabase db query "${TARGET[@]}" -o json "$SQL" 2>/dev/null | python3 -c '
import json, sys
text = sys.stdin.read()
starts = [i for i in (text.find("{"), text.find("[")) if i >= 0]
if not starts:
    sys.exit("No answer from the database. Check the project ref and that migration 0029 is applied.")
data = json.JSONDecoder().raw_decode(text[min(starts):])[0]
if isinstance(data, dict) and "error" in data:
    sys.exit(json.dumps(data["error"]))
rows = data["rows"] if isinstance(data, dict) else data
if not rows:
    print("No scans logged yet.")
scan = None
for r in rows:
    if r["scan"] != scan:
        scan = r["scan"]
        print("\n=== " + scan)
    ms = "" if r["latency_ms"] is None else str(r["latency_ms"]) + " ms"
    detail = r["detail"] if isinstance(r["detail"], dict) else json.loads(r["detail"])
    print("%s  %-15s %-14s %-8s %9s" % (str(r["created_at"])[11:23], r["function_name"], r["step"], r["status"], ms))
    for key, value in detail.items():
        print("      " + key + ": " + (value if isinstance(value, str) else json.dumps(value, ensure_ascii=False)))
'
