# Later

Post-MVP parking lot. Do not pull these into the current scaffold unless a decision record says otherwise.

- Android client in React Native (`apps/android`)
- Licensed sold-comp API (eBay or equivalent) behind the existing `market-pricing` provider interface; the WatchCharts-lite schema and iOS read layer already landed in TB-21
- Cloud sync for wear logs, Feed, follows, and notifications (Collection, Wishlist, and Profile sync; see `docs/decisions/0061-offline-first-cloud-sync.md`)
- Link or clean up the anonymous account after an Apple sign-in, so a guest's old rows leave the leaderboard
- Live iOS Supabase Realtime subscription client behind `MessagingServing` and push notification delivery (APNs)
- Superwall SDK paywall presentation and Restore Purchases wiring on iOS (server webhook verification and entitlement persistence are built)
- Weekly recap generation and universal links / App Store listing assets
- Optional backend migration off Supabase, using the existing service boundaries
