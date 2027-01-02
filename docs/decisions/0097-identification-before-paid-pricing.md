# 0097: Identification before paid pricing

Date: 2027-01-01

## Decision

Photo identification and pricing are separate steps. Identification returns the model, matching/generated artwork, observed traits, rationale and available fun fact, with no valuation. `Find the price` explicitly starts pricing for paid collectors or opens the `scan_price` paywall for Free. Closing that paywall skips the rescue offer and offers `Continue without a price` to open ownership (0108); purchase or restore continues to pricing. Known and unlisted watches both visit the result before Confirm Watch. Skipping pricing saves no price ticket and never schedules a background lookup; artwork still completes independently. `watch-price` checks effective paid access from the server entitlement summary before reading prices or searching. Existing catalog browsing and onboarding samples retain their displayed catalog values.

## Behavior and boundaries

- `identify-watch` retains its response shape for compatibility but always returns `estimate: null`; it no longer reads daily, online or remembered estimates for that response. Existing reference-value reads used to disambiguate identity stay in place.
- iOS strips estimates from older identification responses. `requestPicture` starts immediately; generated artwork and its pending/photo fallback remain independent of access.
- `ScanPricingStep` separates identification, paywall, price and save-only states. Subscribers still explicitly tap `Find the price`. Free purchase/restore resumes pricing after the paywall finishes; dismissal returns directly to saving, with no rescue detour.
- Pricing/report requests require local paid access and server effective paid access. The existing entitlement RPC computes an unlimited watch limit only for paid access; the gate checks that value and fails closed. Verified webhooks remain the server source of truth. If local paid access arrives before the server webhook, pricing briefly retries a 403 access check without starting any server price work until access is verified. Decision 0109 bounds this to four refusals within the 25-second overall deadline; a lost session still stops immediately. Decision 0110 routes rejected cached access to the contextual paywall. After a purchase or restore in that scan, delayed verification keeps the access explanation and retry/save actions without reopening the paywall.
- A skipped scan persists identity, photo/artwork and owner details without a price ticket or valuation. It cannot silently resume pricing on relaunch. Decision 0108 waits for the price result before the normal ownership path; cancellation or failure saves no pending ticket. Older saved pending tickets retain their existing recovery behavior while access remains paid.
- Market refresh updates existing valuations only; it cannot assign a first price to a skipped identification, including after cloud restore. The Saved screen confirms the saved watch without an amount when the collection has no valuation.
- An unvalued first watch does not trigger the collection-value reveal paywall. Existing valued catalog/manual/watchlist flows retain their behavior and the 10-owned-watch cap still applies.
- New events: `scan_price_requested`, `scan_price_skipped`, `scan_save_selected`; the paywall uses placement `scan_price`. Existing pricing resolution, identification and artwork events remain.

## Verification

Run Edge Function type checking and shared tests, scan-lab tests, `WatchAppTests` including schema contracts, and affected UI journeys. Cover free dismissal without rescue, explicit paid lookup, reference changes, no estimate, pending price/artwork, unlisted save, and successful purchase/restore routing. Inspect Light and Dark screenshots. No schema changes or production deployment are part of this change.

The identifying reel labels its final phase `Preparing your watch`; it never claims to be estimating a value before the paid action.

Local verification: Edge Function type checking and 143 shared tests passed; scan-lab passed 48 tests. Focused live HTTP checks passed for unauthenticated, Free, verified active trial and expired access. The full HTTP harness stops at its initial health fixture check because the local catalog has zero entries; no local data reset was performed. Simulator evidence includes the identity-only result, price paywall, direct dismissal to saving, and paid results in Light and Dark.

The primary paywall reserves its trial-timeline space when Monthly or Lifetime is selected. Trial text remains visible and accessible only for Annual, while plan cards and the sticky CTA stay in place.

UI critique: inspected Light/Dark identification and dismissal results, the unlisted confirmation form, paid result, unvalued Saved screen, and Monthly paywall. Artwork stays fully in frame, actions remain above the safe area, unknown values never render as `$0`, and plan switching preserves card/CTA positions. No new P0/P1 visual findings.

Final scan verification: 349 unit tests completed with zero failures (2 opt-in skips: live cloud sync and poster mockups), and the final purchase/free-dismissal UI rerun passed. All scan journeys in the affected-suite run passed, including reference correction, pending artwork/pricing, missing estimates, unlisted watches, and capture errors.

All 35 affected UI journeys passed across the full selection and targeted reruns; the opt-in reel performance test remained skipped. Reruns also verified first-watch value reveal, the Wishlist cap, onboarding plan switching, and collector follow navigation after correcting stale test selectors and fixture assumptions.
