# 0005. PricingCatalog, monthly paywall framing, and 35%-off rescue

Date: 2026-12-20

## Status

Accepted. Pass 2B (`docs/decisions/0008-pass-2b-onboarding-paywall-profile.md`) replaces the Standard / Premium list prices with Monthly `$19.99` and Annual `$9.99/mo` billed `$119.88/year`.

## Context

The local-first paywall listed `$120 / year` and `$360 / year` on generic cards, and dismissing it dropped straight to Free. Collectors need a single price source, App Store-compliant annual disclosure under a `$/mo` anchor, and one rescue offer when they abandon the primary paywall.

## Decision

- `PricingCatalog` owns Standard and Premium annual cents, monthly equivalents, 35%-off rescue cents, yearly savings, formatted `$/mo` and `Billed $X/year` copy, and list / rescue product IDs. All math stays in integer cents.
- List prices: Standard `$120/year` → `$10/mo`; Premium `$360/year` → `$30/mo`.
- Rescue prices (first year, 35% off): Standard `$78/year` → `$6.50/mo` (save `$42/year`); Premium `$234/year` → `$19.50/mo` (save `$126/year`).
- The primary paywall uses collectible `WatchArtworkView` heroes, tactile plan cards with an accent border and checkmark, a 54 pt `#006039` trial CTA, Restore Purchases, and the existing Terms / Privacy sheets.
- Close or Not now on the primary paywall presents the rescue paywall once per paywall session. Rescue offers Continue free to the 3-watch Free tier. A second dismiss does not loop back to rescue.
- Claiming rescue writes `EntitlementState.offer = .rescue` through `LocalWatchAppService`. Profile membership copy and tester controls read that state. Restore Purchases restores the last plan and offer.

## Consequences

- Price copy on Paywall and Profile comes from `PricingCatalog`, not hardcoded strings.
- `WatchAppTests` adds `PricingCatalogTests` for exact cents, `$/mo` formatting, and rescue math, plus a service test that rescue state persists and restores.
- `WatchAppUITests` walks primary paywall → Not now → rescue → Continue free, and a claim path that lands on Standard rescue.
