# 0079: Scan unit tests run in CI

Date: 2026-12-31
Status: Accepted

## Context

`.github/workflows/supabase-ci.yml` ran `deno test --allow-env _shared/*.test.ts`. Without globstar, that glob matches only direct children of `supabase/functions/_shared/`. The seven suites in `_shared/scan/` (`read`, `match`, `models`, `lookup`, `price`, `references`, `artwork`) and `tools/scan-lab/known.test.ts` never ran in CI. The same shallow glob also left `_shared/scan/*.ts` out of the explicit `deno check` list, though function entrypoints still type-checked imported scan modules.

## Decision

- Pass directories to `deno test` so Deno discovers `*.test.ts` recursively. Edge Function tests run as `deno test --allow-env _shared` from `supabase/functions`.
- Type-check `_shared` as a directory: `deno check */index.ts _shared`.
- Run scan-lab tests from `tools/scan-lab` (`deno test`) so they use that folder's `deno.json`. Running `known.test.ts` from `supabase/functions` applies the Edge Function compiler options and fails type-check.
- Trigger the workflow on `tools/scan-lab/**` as well as `supabase/**`.
- Keep `--allow-env` on the Edge Function tests. Scan-lab tests need no extra permissions. Both suites use fakes and need no network or secrets.

## Consequences

- CI now runs the scan and scan-lab unit tests on every matching pull request.
- A change that only touches `tools/scan-lab` starts Supabase CI.
