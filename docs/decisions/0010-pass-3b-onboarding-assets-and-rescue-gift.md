# 0010. Pass 3B: bundled Pass 3 assets, tactile onboarding, and rescue gift paywall

Date: 2026-12-20

## Status

Accepted

## Context

Pass 3A landed borderless tactile surfaces, icon-first chrome, and Wishlist profile actions. Onboarding still used SF Symbols, drawn marketplace marks, six bundled watches, and a first-watch sample picker. Pass 3 visual assets were ready: Style A icons, eight new watch renders, watchmaker and marketplace logos with Dark variants, and a 3D rescue gift.

## Decision

- Bundle 12 Style A icons, `rescue-gift-3d`, eight new `watch-<slug>` PNGs, 19 watchmaker logos, and 8 marketplace logos. Logo imagesets carry a Dark luminosity variant. The catalog copies are the refreshed 512×512 square marks, including contrast-tuned Dark variants. `BrandLogoView` keeps those marks square on brand tiles and buy-location rows.
- Expand `SampleWatchCatalog` to 14 iconic watches. `WatchmakerBrand` maps the 18 favorite-brand choices onto those demo watches, with Rolex Submariner 124060 as the fallback.
- Replace the old question / validation / first-watch path with welcome, collector goal, favorite brand, collecting years, price-check frequency, multi-select buy locations, a three-screen mock scan, social proof, personalizing, and the existing primary paywall.
- Show a progress bar with an inline `chevron.left` back button after welcome. Option cards and brand tiles stay borderless until selected.
- Restyle the rescue paywall around the 3D gift, `35% off` badge, `$6.49/mo` billed annually at `$77.88/year`, and `Claim 35% off`. Primary `X` still opens rescue once per session.

## Consequences

- Wishlist catalog search now includes the eight new references.
- `WatchAppTests` grows to 87 with catalog, brand-mapping, back-navigation, new-question, and primary-to-rescue coverage.
- `WatchAppUITests` walks the new onboarding screens and the restyled rescue paywall.
