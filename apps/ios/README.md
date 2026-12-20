# Watch App for iOS

SwiftUI app for onboarding, Collection, Wishlist, Social Feed, and Profile.

## Open in Xcode

1. On a Mac with Xcode 15+, open `WatchApp.xcodeproj`.
2. Choose the **WatchApp** scheme and an iPhone simulator.
3. Run.

The committed Xcode project is generated from `project.yml`. If you add Swift files or change targets, install [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) and run:

```bash
apps/ios/scripts/generate-project.sh
```

Do not hand-edit `WatchApp.xcodeproj/project.pbxproj`. `project.yml` auto-discovers sources in `WatchApp/`, `WatchAppTests/`, and `WatchAppUITests/`.

The app currently talks to `LocalWatchAppService`, a JSON-backed local store behind the `SupabaseService` protocol, so it builds without API keys. Wear log entries, wishlist rank, invite codes, feed posts, reports, and blocks persist in that local store. Social Feed shows the invite gate until three friends have joined. Profile includes Edit Profile, Blocked Users, Delete Account, and tester controls for feed lock and subscription tier.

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

UI tests: `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh`.

GitHub Actions runs `WatchAppTests` on pull requests and on pushes to `main` (`.github/workflows/ios-ci.yml`).

## Layout

- `project.yml` — XcodeGen spec and source of truth for `WatchApp.xcodeproj`
- `scripts/generate-project.sh` — regenerates the Xcode project
- `WatchApp/DesignSystem` — color, type, spacing, radius, and shared components
- `WatchApp/Models` — types that match `supabase/migrations/0001_initial_schema.sql`. Money is integer cents in Swift; Postgres uses `numeric(12, 2)` dollars. CodingKeys use the SQL column names.
- `WatchApp/Services` — `SupabaseService` protocol and local-first implementation
- `WatchApp/Features` — onboarding, paywall, Collection (portfolio chart, detail, wear log), Wishlist (ranked list, Move to Collection), Feed (invite gate, compose, report, block), and Profile (stats, settings, Delete Account)
- `WatchAppTests` — unit tests, `FeedProfileServiceTests`, and `SchemaContractTests`
- `WatchAppUITests` — XCUITest coverage of onboarding, Collection chart and detail, Wishlist add and Move to Collection, Feed unlock / compose / moderation, Profile edit and Delete Account, and the tab shell

## Next

Add the official Supabase Swift client, implement `SupabaseService` against your project URL and anon key, convert numeric dollar columns to integer cents at that boundary, and keep the service role key off the device.
