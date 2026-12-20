@AGENTS.md

# Living Documentation

Every PR that changes architecture, data models, folder layout, verification scripts, or product behavior MUST update `AGENTS.md`, `CLAUDE.md`, `docs/brief.md`, `docs/decisions/`, and `.cursor/skills/` in the same PR before merge.

`apps/ios/project.yml` is the source of truth for the Xcode project. Regenerate with `apps/ios/scripts/generate-project.sh`. Do not hand-edit `project.pbxproj`.

`SchemaContractTests` must stay green whenever Swift models or `supabase/migrations/0001_initial_schema.sql` change. GitHub Actions runs `WatchAppTests` via `.github/workflows/ios-ci.yml`.

The iOS app is local-first: `LocalWatchAppService` + `LocalStore`. Phase 3 adds the invite-gated Feed, compose / like / report / block, and Profile settings including Delete Account. Phase 4 hardens empty states, Free-tier caps, corrupt-store recovery, and screen-by-screen visual polish. Open the app with `./apps/ios/scripts/generate-project.sh` and `open apps/ios/WatchApp.xcodeproj`. Current counts: `WatchAppTests` 34, `WatchAppUITests` 14.
