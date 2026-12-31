# 0082: Scan matching loads a candidate set, not the whole catalog

Status: proposed December 31, 2026. Prepares TB-33. Not deployed.

## Context

`loadCatalog` paged every `watch_models` and `watch_references` row on each scan. A 41k-reference import would mean about 42 sequential PostgREST calls.

## Decision

- `match_watch_candidates(p_brand, p_tokens, p_refs)` returns that brand's models and at most 200 matching references.
- `watch_references.price_group_id` groups sibling versions of one model whose latest prices sit within 10%. `distinguishing_traits` records dial, metal, or size when those differ inside the model.
- `recompute_price_groups()` is deterministic. `supabase/scripts/recompute-price-groups.sh` runs it only on a local database.
- `import-catalog.ts` upserts a local JSON catalog keyed by brand+reference. It stores no images, defaults to dry-run, and refuses a hosted `SUPABASE_URL`. Do not run it against staging or production.

## Consequences

- A scan with no brand loads no catalog rows.
- Timepiecepedia-derived rows may be imported locally later. This change does not ship that dataset.
