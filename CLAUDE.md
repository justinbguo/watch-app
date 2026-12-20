@AGENTS.md

# Living Documentation

Every PR that changes architecture, data models, folder layout, verification scripts, or product behavior MUST update `AGENTS.md`, `CLAUDE.md`, `docs/brief.md`, `docs/decisions/`, and `.cursor/skills/` in the same PR before merge.

`apps/ios/project.yml` is the source of truth for the Xcode project. Regenerate with `apps/ios/scripts/generate-project.sh`. Do not hand-edit `project.pbxproj`.

`SchemaContractTests` must stay green whenever Swift models or `supabase/migrations/0001_initial_schema.sql` change. GitHub Actions runs `WatchAppTests` via `.github/workflows/ios-ci.yml`.

The iOS app is local-first: `LocalWatchAppService` + `LocalStore`. Phase 3 adds the invite-gated Feed, compose / like / report / block, and Profile settings including Delete Account. Phase 4 hardens empty states, Free-tier caps, corrupt-store recovery, and screen-by-screen visual polish. Segment 1 of the UI overhaul lands adaptive `AppTheme`, Helvetica typography, `#006039` buttons, the icon-only `FloatingIconTabBar`, `Haptics`, and asset-ready `WatchArtworkView`. Segment 2 bundles the six `watch-<slug>` collectible PNGs and replaces hardcoded onboarding with a data-driven `OnboardingFlow`, validation slides, and a personalizing step. Segment 3 adds `PricingCatalog`, a `$/mo` primary paywall, and a once-per-session 35%-off rescue paywall. Segment 4 finishes the overhaul with a Robinhood-style full-bleed Collection chart, grouped Profile rows, and a whole-app anti-slop pass. Pass 2A adds bundled JetBrains Mono, tracking tokens, borderless watch artwork, a state-driven tab shell, compact same-row headers, and a two-step Wishlist add flow. Pass 2B adds onboarding icons and marketplace marks, a slower personalizing loader, Monthly vs Annual paywall anchoring, and an icon-led Profile. Open the app with `./apps/ios/scripts/generate-project.sh` and `open apps/ios/WatchApp.xcodeproj`. Current counts: `WatchAppTests` 79, `WatchAppUITests` 16.
