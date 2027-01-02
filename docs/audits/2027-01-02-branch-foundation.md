# Branch foundation — January 2, 2027

Integration branch: `ai-scan-2`, starting at `407cb22` plus the user's pending work. The user requested cross-agent reconciliation on this branch. A pre-integration backup of changed and new non-ignored files is at `/tmp/timebox-foundation/pre-integration.tar.gz`; secrets and ignored build products are excluded.

## Agent and worktree disposition

Recent app agents are idle or completed. The separate workflow agent is isolated in `/private/tmp/watch-app-agent-workflow`; its reviewed changes are committed as `1620ad4`. This task owns semantic integration and combined verification.

| Worktree / branch | Disposition |
| --- | --- |
| Current `ai-scan-2` | Foundation: preserves Gallery, paired capture, catalog, follow-ups, manual entry, pricing separation, stories and access recovery. |
| `chore/agent-workflow` | Workflow safeguards from `1620ad4` integrated with a semantic merge of shared docs and HTTP verification. Decision 0111 belongs to that work; 0112 records consolidation. |
| `feat/add-watch-source-menu` | Link import and source capabilities already integrated by 0105. Old source tray is superseded by camera-first 0106. Preserve dirty worktree; do not merge wholesale. |
| `feat/caseback-scan` | Paired capture already integrated by 0096/0105. Preserve dirty worktree; do not overwrite the newer scan flow. |
| `fix/scan-failures`, `feat/catalog-browse`, `feat/scan-follow-up` | Catalog browsing, questions, diagnostics, typed answers and back-photo support integrated by 0105. Older scan visuals are superseded by 0098–0109. |
| `fix/exact-watch-price` | Rare-complication safeguards integrated in runtime pricing and its tests. |
| `feat/scan-loupe` | Old visual implementation superseded; retain its scratch files. |
| `feat/scan-borrow` | Large older dirty snapshot, overlapping the present implementation. Preserve for reference; not an integration source. |
| `feat/timepiecepedia-import` | Four catalog-import commits remain outside this foundation intentionally, as recorded in the earlier app audit. Separate tooling/data task; do not import or mutate catalog data here. |
| `feat/scan-lab` | Existing committed lab baseline is already an ancestor. Untracked full-page experiment and device build outputs remain local. Current Exa/Grailzee tools remain research-only. |
| `feat/supabase-backend`, `feat/cloud-sync`, `feat/onboarding-first-watch` | Their committed work is already an ancestor. Preserve backend scratch files. |
| Detached baseline / staging-deploy | Read-only reference checkouts; no changes needed. |

The full inspected inventory is `/tmp/timebox-foundation/worktree-inventory.json`. Missing ancestry is not a reason to cherry-pick: several features were integrated manually and subsequently changed.

## Conflicts addressed

- Preserve the newest scan-access recovery from 0110 alongside the six-stage scan experience and manual entry.
- Reconcile old documentation describing a source tray, rotating catalog reel, serif watch names, and automatic pricing with the current camera, photo inspection, Inter identities, and explicit server-gated price search.
- Merge workflow guidance without replacing newer scan tests, migrations, or product decisions with the workflow worktree's older base.
- Performance scripts previously bypassed simulator coordination. All now share the simulator lock; live backend measurements also acquire the backend lock first. Temporary-resource regression checks verify waiting and resumption without touching real simulators.
- Keep generated Python caches out of version control.

## Verification

Completed checks:

- `make check SCOPE=workflow`: passed concurrency, nested-lock, cancellation, failure-propagation, dispatch and environment-preservation checks.
- `make check SCOPE=backend`: passed Edge Function and scan-lab type checks, shared unit tests, research-lab tests, and catalog importer tests. Evidence: `/tmp/timebox-foundation/backend-combined.log`.
- `make check SCOPE=db`: clean local reset through migration 0032, idempotent seed replay, all pgTAP access/domain checks, and live HTTP integration passed under the merged shared lock. Evidence: `/tmp/timebox-foundation/backend-locked.log`.
- `WatchAppTests`, including schema contracts, and all selected UI journeys: passed, with only the existing opt-in skips. Evidence: `/tmp/watch-app-verify/20270102-104700/summary.txt` and `xcodebuild.log`.
- Reviewed exported core, camera, paywall, scan, manual-entry and access-recovery screenshots in light, dark and accessibility text configurations. No blocking visual issues found in those captures. Screens: `/tmp/watch-app-verify/20270102-104700/screens`; review contact sheets: `/tmp/timebox-foundation/`.
- Generated Xcode project and scheme reproduce from `project.yml`; an isolated generation differs only in relocated source paths. Every Swift file has source membership.
- No migration-number collisions, conflict markers, detected credential material in changed text files, or unintended whitespace errors. The archived `0096-staging-caseback.patch` retains required single-space context markers; the staged whitespace check passes with that artifact excluded. Legacy decision numbers 0036, 0045, 0081 and 0087 each have two distinct historical filenames; cite their full filenames rather than treating the number as unique. New decisions 0111–0112 have distinct ownership.

Source files under the app, its tests, Edge Functions, migrations and scan lab remained unchanged during the combined run. This verifies the preserved feature combination rather than an intermediate agent version.

Fixture checks do not prove real watch-recognition accuracy, production pricing quality, phone installation, or Release configuration. This consolidation does not deploy any environment or install a phone build.
