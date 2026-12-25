# TimeBox for iOS

SwiftUI app for onboarding, Collection, Wishlist, Social Feed, and Profile. The home-screen display name is TimeBox. The Xcode scheme and targets stay `WatchApp`.

## Open in Xcode

On a Mac with Xcode 15+, from the repo root:

```bash
./apps/ios/scripts/generate-project.sh
open apps/ios/WatchApp.xcodeproj
```

Then choose the **WatchApp** scheme and an iPhone simulator, and Run.

The committed Xcode project is generated from `project.yml`. If you add Swift files or change targets, install [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) and regenerate.

Do not hand-edit `WatchApp.xcodeproj/project.pbxproj`. `project.yml` auto-discovers sources in `WatchApp/`, `WatchAppTests/`, and `WatchAppUITests/`.

The app currently talks to `LocalWatchAppService`, a JSON-backed local store behind the `SupabaseService` protocol, so it builds without API keys. Wishlist rank, invite codes, feed posts, reports, and blocks persist in that local store. Wears logged from Collection persist there as `wearLogs`. A corrupt or unreadable `store.json` recovers to a clean default state. Social Feed previews three collector posts while locked, then shows the invite overlay after the collector scrolls past the third post. Compose stays locked until three friends have joined. If every author is blocked, Feed shows "Your feed is quiet" with Manage Blocked Users. Feed messaging keeps an in-memory inbox of collector-to-collector threads for the session. App modals use `CustomPopupOverlay` instead of native sheets. Add Watch opens a full-bleed Halide camera HUD. Profile shows your watches, wishlist, posts, follow counts, and collection value. Its gear opens Settings, with Blocked Users, Delete Account, and tester controls for feed lock and subscription tier, including the 35%-off rescue offer. Free holds 3 watches. `PricingCatalog` is the integer-cent source for `$/mo` and annual paywall copy.

## Tests

Unit and schema contract tests (`WatchAppTests`):

```bash
xcodebuild test \
  -project apps/ios/WatchApp.xcodeproj \
  -scheme WatchApp \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  -only-testing:WatchAppTests
```

Pick `<UDID>` from `xcrun simctl list devices available`. `SchemaContractTests` reads `supabase/migrations/0001_initial_schema.sql` and fails if Swift `CodingKeys` or enum raw values drift from Postgres.

UI tests: `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh` runs the journeys your uncommitted changes can affect, plus `WatchAppTests`. Add `--base main` for committed work, `--all` for every journey, or `--list` to preview.

GitHub Actions runs `WatchAppTests` on Mac Catalyst for pull requests and on the iPhone simulator for pushes to `main` (`.github/workflows/ios-ci.yml`).

## Layout

- `project.yml` — XcodeGen spec and source of truth for `WatchApp.xcodeproj`
- `scripts/generate-project.sh` — regenerates the Xcode project
- `WatchApp/DesignSystem` — runtime `AppTheme`, `Haptics`, `WatchArtworkView`, Style A icons, shared components, Pass 4 primitives (`Primitives.swift`), and `CustomPopupOverlay`. Visual rules live in repo-root `DESIGN.md`.
- `WatchApp/Models` — types that match `supabase/migrations/0001_initial_schema.sql`. Money is integer cents in Swift; Postgres uses `numeric(12, 2)` dollars. CodingKeys use the SQL column names. `PricingCatalog` owns plan prices, `$/mo` equivalents, and 35%-off rescue math.
- `WatchApp/Services` — `SupabaseService` protocol and local-first implementation
- `WatchApp/Features` — data-driven onboarding (`OnboardingFlow`), primary `$/mo` paywall and 35%-off rescue paywall, Collection (Robinhood-style portfolio chart, list / two-column / three-column layouts, share card, detail, Confirm Watch), Wishlist (For you discovery grid, brand tabs, heart to save, detail page with target price and notes, Move to Collection), Feed (invite gate, compose, report, block, messages inbox and 1:1 threads), and Profile (grouped stats, membership, collecting goal, settings, Delete Account)
- `WatchApp/Resources/Assets.xcassets` — adaptive color tokens, the TimeBox App Icon (`AppIcon.appiconset/timebox-appicon-1024.png`), plus bundled `watch-<slug>` collectible PNGs
- `WatchAppTests` — unit tests: currency math, `PricingCatalogTests`, portfolio aggregation and chart formatting, local persistence, demo-cap replacement, Feed/Profile services, `MessagingStoreTests`, `LocalStoreResilienceTests`, `WatchArtworkAssetTests`, `OnboardingFlowTests`, `WatchCatalogTests`, `AddWatchFlowTests`, `WishlistDiscoveryTests`, `CollectionViewModeTests`, `CollectionShareRendererTests`, `WatchScanFlowTests`, and `SchemaContractTests`
- `WatchAppUITests` — XCUITest journeys covering the full onboarding question / validation / personalizing path, empty states, Collection chart, view-mode switching, Log Wear, share pop-up, camera-first Add Watch, and detail, Wishlist heart save, target editing, Undo, and Move to Collection, Free-tier caps, primary paywall to 35%-off rescue, Feed unlock / compose / moderation / blocked empty state, Messages inbox and send, Profile edit and Delete Account, the tab shell, and a 10-screen capture pass

## Next

Add the official Supabase Swift client, implement `SupabaseService` against your project URL and anon key, convert numeric dollar columns to integer cents at that boundary, and keep the service role key off the device.
