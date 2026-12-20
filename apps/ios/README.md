# Watch App for iOS

SwiftUI starter for Collection, Wishlist, Social Feed, and Profile.

## Open in Xcode

1. On a Mac with Xcode 15+, open `WatchApp.xcodeproj`.
2. Choose the **WatchApp** scheme and an iPhone simulator.
3. Run.

The app currently talks to `LocalWatchAppService`, a JSON-backed local store behind the `SupabaseService` protocol, so it builds without API keys. Social Feed shows the invite gate until three friends have joined.

## Layout

- `WatchApp/DesignSystem` — color, type, spacing, radius, and shared components
- `WatchApp/Models` — types that match `supabase/migrations/0001_initial_schema.sql`, with money stored as integer cents
- `WatchApp/Services` — `SupabaseService` protocol and local-first implementation
- `WatchApp/Features` — onboarding, paywall, and the four tabs

## Next

Add the official Supabase Swift client, implement `SupabaseService` against your project URL and anon key, and keep the service role key off the device.
