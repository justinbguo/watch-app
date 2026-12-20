# Watch App for iOS

SwiftUI starter for Collection, Wishlist, Social Feed, and Profile.

## Open in Xcode

1. On a Mac with Xcode 15+, open `WatchApp.xcodeproj`.
2. Choose the **WatchApp** scheme and an iPhone simulator.
3. Run.

The app currently talks to `StubSupabaseService`, so it builds without API keys. Social Feed shows the invite gate until three friends have joined.

## Layout

- `WatchApp/Design` — color, type, spacing, radius, and shared components
- `WatchApp/Models` — types that match `supabase/migrations/0001_initial_schema.sql`
- `WatchApp/Services` — `SupabaseService` protocol and stub
- `WatchApp/Features` — the four tabs and empty / gated states

## Next

Add the official Supabase Swift client, implement `SupabaseService` against your project URL and anon key, and keep the service role key off the device.
