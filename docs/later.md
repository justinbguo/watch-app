# Later

Post-MVP parking lot. Do not pull these into the current scaffold unless a decision record says otherwise.

- Android client in React Native (`apps/android`)
- Licensed price data source (needed before release: placeholder values in `catalog_price_history` no longer carry a label)
- Live iOS `SupabaseWatchAppService` sync layer replacing `LocalWatchAppService` when `SupabaseConfiguration.current()` is active
- Live iOS Supabase Realtime subscription client behind `MessagingServing` and push notification delivery (APNs)
- Superwall SDK paywall presentation and Restore Purchases wiring on iOS (server webhook verification and entitlement persistence are built)
- Weekly recap generation and universal links / App Store listing assets
- Optional backend migration off Supabase, using the existing service boundaries
