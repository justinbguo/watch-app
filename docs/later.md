# Later

Post-MVP parking lot. Do not pull these into the current scaffold unless a decision record says otherwise.

- Android client in React Native (`apps/android`)
- Licensed price data source (needed before release: placeholder values in `catalog_price_history` no longer carry a label)
- Cloud sync for wear-log history and notifications (Feed posts, likes, comments, follows, report/block, and the invite gate sync; see `docs/decisions/0062-social-feed-sync-uploads-and-referrals.md`)
- Link or clean up the anonymous account after an Apple sign-in, so a guest's old rows leave the leaderboard
- Live iOS Supabase Realtime subscription client behind `MessagingServing` and push notification delivery (APNs)
- Superwall SDK paywall presentation and Restore Purchases wiring on iOS (server webhook verification and entitlement persistence are built)
- Weekly recap generation and universal links / App Store listing assets
- Optional backend migration off Supabase, using the existing service boundaries
