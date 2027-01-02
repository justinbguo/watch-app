# Task: consistent agent workflow

- Goal: make isolated implementation, verification and human review reproducible across agent tools.
- Done when: shared rules replace duplicate agent instructions; a PR template, component setup/check entry points, backend locking, release runbook and workflow regression checks exist.
- Owner: the primary agent for this workflow task. Integration owner: the separate task coordinating the existing `ai-scan-2` checkout; human reviewer owns merge. This worktree is not applied wholesale to that checkout.
- Branch / worktree: `chore/agent-workflow` / `watch-app-agent-workflow`.
- Base: `407cb22a081cea41a13099360940b82e0d9cf2a7` from fetched `origin/main`.
- Owned paths: `AGENTS.md`, `CLAUDE.md`, `Makefile`, `scripts/`, workflow docs and template, Cursor workflow/documentation rules, verification guidance, `.github/pull_request_template.md`, workflow CI, Supabase CI, and the lock entry points in `supabase/scripts/verify-{db,functions}.sh`. Also the one-line nullable-value correction in `tools/scan-lab/color-lab.ts` needed for its existing `deno task test` typecheck.
- Shared docs: this task changes only workflow guidance in `DESIGN.md`, `docs/brief.md`, and the verification instructions. Product and app implementation remain owned by their existing tasks.
- Dependencies: no unfinished app changes are included. The existing `ai-scan-2` checkout has unrelated pending work; do not stage, stash, or reset it.
- Verification: `make check SCOPE=workflow`, component dispatch smoke checks, syntax/link checks, and backend typecheck/unit tests. CI covers both macOS/Linux workflow checks and real backend integration.
- Out of scope: production changes, dependency/vendor additions, app behavior, account setup, TestFlight upload, and merging.

## Integration notes

The pending `ai-scan-2` edits also change `AGENTS.md`, `CLAUDE.md`, verification guidance, and `verify-functions.sh`. When integrating, retain its implementation changes and move new product guidance to the appropriate canonical docs instead of restoring duplicated history in the agent guide. Old worktrees need these wrappers or explicit coordination before sharing local Supabase.

The scan-lab typecheck correction matches the one already pending in `ai-scan-2`: pass the nullable estimate directly to `show`, which accepts null, instead of converting null to unsupported undefined. It is included here so the workflow branch can verify independently; no other pending app changes are included.

## Verification handoff

- Passed: `make check SCOPE=workflow` (process locking, cancellation, nested invocations, failure propagation, script dispatch, setup preservation).
- Passed: `make check SCOPE=backend` (Edge Function typecheck/unit tests, full scan-lab typecheck and tests, importer tests).
- Passed: shell syntax, `git diff --check`, relative documentation links, and workflow YAML parsing.
- The affected-journey preview selects no UI journeys for these changes. No simulator run, local database reset, staging deployment, or TestFlight upload was performed. The integration task owns combined app/database verification; CI runs the real local backend suite and checks the workflow on macOS and Linux.
- When integrating the compact guide, preserve the current checkout's decisions 0095–0110 and product guidance in the canonical sources. Apply the small lock preamble to the current `verify-functions.sh`, retaining all its newer HTTP checks. Keep the existing `color-lab.ts` correction if already present. Decision 0111 is reserved for this task.
