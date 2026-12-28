# 0062: StoreKit 2 subscriptions and server entitlement sync

Date: 2026-12-28
Status: Accepted

## Context

TB-18. The backend already verifies Superwall webhooks and stores `entitlements` (0059). iOS auth sessions (0060) and offline-first Collection sync (0061) landed next. The Paywall still started a local trial, Restore Purchases only replayed the last local plan, and `GET /functions/v1/me-entitlements` was unused. Paid watches past the Free cap could not upload, because the server still saw a free entitlement.

## Decision

1. **StoreKit 2 behind `PurchaseServing`.** `StoreKitPurchaseService` loads `PricingCatalog.storeProductIDs` (`watchapp.standard.monthly`, `watchapp.standard.annual`, `watchapp.standard.annual.rescue`), purchases, restores with `AppStore.sync()`, and listens for `Transaction.updates`. Simulator runs use `apps/ios/TimeBox.storekit` with a 7-day introductory trial. `-UITestMode` and unit tests use `StubPurchaseService`.
2. **Superwall-ready boundary.** Paywall CTAs call `PurchaseCoordinator`. `PaywallPresenting` keeps the local Paywall and Rescue screens as the default presenter so a later Superwall SDK can wrap presentation without rewriting purchase or entitlement logic. The Superwall SDK is not added in this change.
3. **Server entitlements are authoritative when reachable.** After launch, purchase, and restore, `EntitlementSync` calls `me-entitlements` through `SupabaseHTTPClient` and the Keychain session. The last confirmed plan stays in `LocalStore` when the device is offline. A verified StoreKit purchase keeps Pro locally while the webhook is still in flight. When the server reports Free and StoreKit has no current entitlement, the cached paid plan drops.
4. **Paywall wiring.** `Start 7-day free trial`, Rescue `Claim 35% off`, and Restore Purchases run the live purchase path, with loading and error copy in the existing footer slot. The Free 3-owned-watch cap still excludes demo watches. Canceled plans keep paid access through `expiresAt`.
5. **Webhook hardening.** HMAC `x-superwall-signature` now requires `x-superwall-timestamp` inside the 5-minute replay window. Svix verification, idempotent `webhook_events`, and out-of-order guards stay as in 0059.

## Consequences

- Superwall dashboard products, the webhook secret, and App Store Connect subscriptions still have to be configured before a production purchase writes `entitlements`.
- Personal Team builds cannot sell App Store products. Simulator testing uses the StoreKit configuration file.
- Remote Superwall paywall presentation stays in `docs/later.md`.
