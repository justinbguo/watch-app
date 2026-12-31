# Later

Post-MVP parking lot. Do not pull these into the current scaffold unless a decision record says otherwise.

- Android client in React Native (`apps/android`)
- Licensed sold-comp API (eBay or equivalent) to fill `watch_price_daily`; the schema and iOS read layer already landed in TB-21
- Cloud sync for wear-log history and notifications (Feed posts, likes, comments, follows, report/block, and the invite gate sync; see `docs/decisions/0063-social-feed-sync-uploads-and-referrals.md`)
- Link or clean up the anonymous account after an Apple sign-in, so a guest's old rows leave the leaderboard
- Live iOS Supabase Realtime subscription client behind `MessagingServing` and push notification delivery (APNs). Messaging RLS, report checks, and Realtime publication landed in `docs/decisions/0081-live-messaging-rls.md`.
- Superwall SDK paywall presentation on iOS (StoreKit 2 purchase, restore, and `me-entitlements` sync landed in TB-18; remote Superwall paywalls can wrap `PurchaseServing` later)
- Weekly recap generation and universal links / App Store listing assets
- Optional backend migration off Supabase, using the existing service boundaries
- Wire `identify-watch`, `watch-price`, scan limits, the AI spend cap, eBay daily stop, photo search, the Free watch cap, Feed invite count, and the iOS app to `public.app_config` (TB-73 v1 stored the values and the admin editor; runtime still uses the current hardcoded and private-table sources)
- The `app_config` free watch cap seed must follow TB-52 (keep 3 until that change lands, then match the new Free cap)
- Push notification sending from the admin dashboard, after TB-24 lands APNs
- Deploy the admin dashboard (static host + Auth redirect URLs + first admin allowlist row). v1 is local-only
