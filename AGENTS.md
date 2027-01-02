# TimeBox: agent guide

## App

For watch collectors, TimeBox turns a photo of a watch into its model, value over time, and a collection portfolio in seconds. The official product name is TimeBox. The App Store listing name is TimeBox: Collection Tracker. The home-screen display name is TimeBox. Internal Swift module, Xcode targets, schemes, and bundle IDs stay `WatchApp` / `WatchAppTests` / `WatchAppUITests`.

UX references: Copilot Money (portfolio charts), Depop / Airbnb (swipeable cards), Cal AI / PictureThis (camera to fast result). Domain watch-outs: market pricing now caches condition-agnostic values in `watch_price_daily`; a licensed sold-comp API should still replace the web-grounded provider before treating the numbers as production-grade. Collection-value privacy, App Store report/block for user content, Sign in with Apple if Google sign-in is offered.

Annual: $49.99/year, shown as $4.16/mo with "Billed $49.99/year" and a Save 58% anchor against Monthly. Monthly: $9.99/mo, billed monthly. Lifetime: $149.99 once. A 50%-off first-year rescue offer on Annual is $24.99/year ($2.08/mo). `PricingCatalog` is the integer-cent source of truth for those amounts. Free holds 10 watches; Monthly, Annual, and Lifetime have no limit. Annual has a 7-day free trial. Track install-to-trial, trial-to-paid, and activation (logged 2+ watches).

## Stack (nothing else)

- Backend: Supabase (Postgres + Auth + Storage + Edge Functions). This overrides the playbook Cloudflare default. See `docs/decisions/0001-supabase-backend.md`.
- Data access: thin service boundaries (`SupabaseService` on iOS; Edge Functions on the server). No ORM. Schema lives in `supabase/migrations/*.sql`.
- Auth: Supabase Auth. Anonymous use first where the product allows it, then Sign in with Apple, Google, and email. Account deletion must delete server data.
- Storage: Supabase Storage buckets `watch-photos` and `avatars`. Validate upload size and type.
- AI: configured OpenAI/OpenRouter readers through Edge Functions; `scanAiConfig` in `_shared/ai.ts` owns the defaults and cross-vendor fallback. Timeout, per-user quotas, output validation, and cost logging are required. Model stories use the bounded shared cache from decision 0109.
- Payments: StoreKit 2 behind `PurchaseServing`; Superwall may wrap that boundary later. `entitlements` is the server source of truth, written only by verified webhooks. The app reads its own entitlement row.
- Analytics: `events` table (`snake_case` names). Every user-visible feature emits an event.
- iOS: SwiftUI (`apps/ios`). The Xcode project is generated from `apps/ios/project.yml`. See `docs/decisions/0002-xcode-project-structure.md`. Android (React Native) is parked in `docs/later.md`.
- Admin: Vite + React dashboard in `apps/admin`. Admin-only Supabase Auth, allowlist table, and RPCs. See `docs/decisions/0082-admin-dashboard.md`.

## Task and git workflow

These rules apply to Codex, Claude Code, Cursor, and other agents. User instructions take precedence. Read [docs/development.md](docs/development.md) before starting implementation.

The integrated development foundation is `ai-scan-2` (decision 0112). Until it reaches `main`, work depending on its scan/design/catalog changes must branch from the foundation's committed revision, not the older `origin/main`. Record that exact base in the task brief. The [foundation audit](docs/audits/2027-01-02-branch-foundation.md) classifies existing worktrees; do not merge their old implementations wholesale.

1. Inspect `git status --short --branch` and `git worktree list`. Leave unrelated pending changes intact; never stash, reset, commit, or copy another task's changes into your branch.
2. One implementation task, one branch, one worktree. Fetch `origin`, then create from `origin/main`: `git worktree add ../watch-app-<task> -b <type>/<task> origin/main`. A user-named existing branch/checkout is an explicit exception. A dependent task must name its committed base; uncommitted changes do not travel with a worktree.
3. Before parallel implementation, agree on a task brief using [docs/tasks/TEMPLATE.md](docs/tasks/TEMPLATE.md): goal, done when, owner, exact base commit, branch, owned files, dependencies, integration owner, and verification. Read-only review may share a checkout. Do not assign the same files to simultaneous writers.
4. Coordinate shared files explicitly: `AppState.swift`, design primitives, `project.yml` and its generated project, migrations, and canonical docs. Serialize edits or have the integration owner apply them. Reserve migration/decision numbers across tasks before creating files. Test the combined changes again after integration.
5. All edits, builds, and tests run in the task's worktree. Stage explicit paths only (`git add <path> …`), never `git add .` or `git add -A`. Review `git status`, `git diff --cached --stat`, and the staged diff before committing. Use Conventional Commit types for branch names and commit subjects.
6. Push only the task branch. Open a draft PR with the `AI` label and [.github/pull_request_template.md](.github/pull_request_template.md). Keep it draft; a human reviews and merges. Never push to `main`. After merge, remove only a clean worktree whose task is finished; never force removal or discard pending work.

## Commands

Run `make help` for the entry points. They use existing tools; no new package manager is required. Setup preserves existing environment files and never copies credentials from another worktree.

For live local iOS configuration, see [apps/ios/README.md](apps/ios/README.md): Debug optionally includes gitignored `Secrets.xcconfig`; tests ignore it and Release needs explicit configuration. Exa/Grailzee pricing experiments remain local-only under `tools/scan-lab`; start with `deno task exa:plan` there and follow its README/decision 0095 before credentialed runs. Runtime pricing is unchanged by those experiments.

| Do | Run |
|---|---|
| Prepare iOS / backend / admin | `make setup SCOPE=ios` / `backend` / `admin` |
| Unit + schema contract tests | `make check` (defaults to `SCOPE=ios`) |
| Affected UI journeys + unit tests | `make check SCOPE=ui BASE=origin/main` |
| Preview affected journeys | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --base origin/main --list` |
| Rerun a failed journey | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only <testName> --keep` |
| Backend typecheck + unit tests | `make check SCOPE=backend` |
| SQL + live HTTP checks, including LOCAL reset | `make check SCOPE=db` |
| Admin lint, typecheck, tests | `make check SCOPE=admin` |
| Workflow script regression checks | `make check SCOPE=workflow` |
| Start / stop / reset / serve local Supabase | `make backend-start` / `backend-stop` / `backend-reset` / `backend-serve` |
| New migration | `supabase migration new <name>` |
| Regenerate Xcode project | `apps/ios/scripts/generate-project.sh` |
| Share poster mockups | `.cursor/skills/verify-watch-app/scripts/share-mockups.sh` (`--studio` adds share-screen shots) |
| Open with N watches | `.cursor/skills/verify-watch-app/scripts/share-mockups.sh --open 9` |
| Staging / TestFlight | [docs/releasing.md](docs/releasing.md) |

Use the wrappers for local Supabase operations: worktrees share its container and ports. The lock must span reset through test completion. A reset deletes local data; coordinate with the current backend owner first. Direct `verify-db.sh` and `verify-functions.sh` calls also acquire the lock. Old worktrees and raw CLI calls do not; do not run them concurrently. iOS verification already queues through its own shared lock. Pick available simulators with `xcrun simctl list devices available`; never assume a device name exists.

## Living documentation

Update the canonical documents affected by the change in the same PR. Fix any statement your change makes wrong; do not append the same history to every file. `CLAUDE.md` is only an import of this guide. This replaces the old requirement to touch six documentation locations for every feature.

| Subject | Source of truth |
|---|---|
| Agent rules, stack, commands | `AGENTS.md`; workflow details in `docs/development.md` |
| Product behavior, scope, pricing | `docs/brief.md`; onboarding detail in `docs/onboarding.md` |
| Visual identity, tokens, motion, UI critique | `DESIGN.md` |
| Data model, auth, sync | `docs/backend.md`, SQL migrations, `SchemaContractTests` |
| Decisions and tradeoffs | `docs/decisions/NNNN-title.md` |
| Verification recipes / affected journeys | Relevant `.cursor/skills/` files and `SCREENS` in `affected-tests.py` |
| Release procedure / parked work | `docs/releasing.md` / `docs/later.md` |

A workflow or architecture change needs a decision record. A UI change updates design guidance only if the design rules change, and feature verification guidance when journeys change. Do not write test counts in docs. Earlier implementation passes remain in git history and decision records, not the always-loaded agent guide.

## Rules

1. Run relevant checks before done. iOS changes require `WatchAppTests` (including `SchemaContractTests`); UI changes also require the affected journeys and screenshot review. Use `--all` only when the user asks or before a release. Add new screens/journeys to `SCREENS` in `affected-tests.py`. SQL changes require a clean local reset and RLS/RPC tests. Report blocked checks honestly.
2. Ask before adding dependencies or vendors. Do not introduce a second backend, auth provider stack, or ORM.
3. Keep database, auth, and storage calls behind thin service boundaries. AI calls stay server-side, with timeout/fallback, output validation, quotas, and an `ai_call` cost record. AI keys and the service role key never ship in a client.
4. Follow `DESIGN.md` and existing design tokens/components. Read `.cursor/skills/swiftui-design-craft/SKILL.md` for SwiftUI work; it is subordinate to `DESIGN.md`. Every user-visible feature emits a `snake_case` event.
5. Schema changes are SQL migrations, staging first. Enable RLS and write explicit policies and GRANTs for every new `public` table. Update Swift `CodingKeys` and `SchemaContractTests` in the same PR.
6. Never touch production data, deploy to production, or commit secrets. Production changes and App Store submission are human-only. Entitlements are written only by verified Superwall / App Store webhooks.
7. `apps/ios/project.yml` is the Xcode source of truth. Never hand-edit `project.pbxproj`. Regenerate and commit the generated project after adding sources or changing targets.
8. Preserve local-first behavior: `LocalWatchAppService` writes `LocalStore` first; `CloudSync`, `FeedSync`, and configured `LiveMessagingStore` own background sync. Analytics alone must not trigger sync. Use fixtures for UI tests; real-device and release verification must also exercise the configured backend.
9. `PricingCatalog` owns integer-cent pricing. The current purchase path is StoreKit 2 through `PurchaseServing`; Superwall may wrap that boundary. `EntitlementSync` reads server entitlement state. Keep sample data distinct from owned watches and respect collection-value privacy.
10. Park non-launch work in `docs/later.md`. See the release guide for known placeholders and release blockers; do not treat a passing fixture journey as evidence those integrations ship.

## Schema contract


`apps/ios/WatchAppTests/SchemaContractTests.swift` reads all ordered `supabase/migrations/*.sql` files from disk (`CREATE TABLE` and `ALTER TABLE`) and checks Swift `CodingKeys` and enum raw values against Postgres columns and `CHECK (... IN (...))` constraints.

Intentional client-only fields, documented in `SchemaContractTests`:

- `FeedPost` projected/view fields: `author_display_name`, `author_handle`, `liked_by_me` (projected by `get_feed` RPC)
- `Referral.invitee_display_name` and `BlockedUser.display_name` / `BlockedUser.handle`
- `UserProfile` is a computed Profile-tab snapshot, not a table

Money stays integer cents in Swift (`costCents`, `estimatedValueCents`, and so on). Postgres stores those amounts as `numeric(12, 2)` dollars on `cost`, `estimated_value`, `estimated_price`, `preferred_price_min`, `preferred_price_max`, and `estimated_market_value`. CodingKeys use the SQL column names. `MoneyConverter` provides base-10 `Decimal` conversion for live `SupabaseHTTPClient` sync.

## Done means

The relevant checks pass, the changed behavior works in the running app or local backend, events and access policies match the feature, canonical docs are current, and the draft PR records verification and limitations. The integration owner verifies the combined result; a human merges.
