# 0008. Pass 2B: onboarding marks, Monthly vs Annual paywall, and icon-led Profile

Date: 2026-12-20

## Status

Accepted

## Context

Pass 2A landed mono type, borderless artwork, and a custom tab shell. Remaining product gaps were collector-facing: onboarding options lacked icons and marketplace marks, two question titles missed punctuation, the personalizing loader raced past UI tests, the paywall still sold Standard vs Premium instead of Monthly vs Annual, and Profile buried upgrade, sign-in, and settings in mixed rows.

## Decision

- Permanent design and engineering rules live in `.cursor/rules/watchapp-design-and-engineering.mdc`.
- Onboarding option rows show accent SF Symbols. Buy-location rows use 29 pt `MarketplaceBrandMark` badges for Chrono24, Bezel, Grailzee, eBay, The 1916 Company, Authorized Dealer, Whatnot, and Reddit r/watchexchange.
- Question titles keep terminal punctuation. Frequency options are `Every few years`, `About once a year`, `2–3 times a year`, and `Quarterly or more`. Yearly goals are `1 watch`, `2–3 watches`, `4–6 watches`, and `7+ watches`.
- `Personalizing your experience` runs about 3.8 seconds in normal launches, with stepped lines that echo the collector's answers. `-UITestMode` holds the slide for about 900 ms so UI tests can observe `personalizing-title`.
- `PricingCatalog` now sells two Standard plans. Annual is pre-selected at `$9.99/mo` billed `$119.88/year` with a `Save 50%` pill. Monthly is `$19.99/mo` billed monthly. The 35%-off rescue offer anchors on Annual at `$6.49/mo` billed `$77.88/year`. Rescue math applies 35% to the `$9.99` monthly equivalent, then multiplies by 12, so the displayed cents stay exact.
- Paywall price type uses JetBrains Mono at 23 pt. The primary CTA and rescue claim CTA sit higher by tightening hero size and vertical spacing. Rescue no longer repeats a second price recap under the plan card.
- Profile opens with a two-tone `Your Profile` header, avatar, plan label (`Free plan`, `Annual plan`, `Monthly plan`), and an `Upgrade` pill. Grouped cards cover mock Apple / Google continue rows, collection stats with one `Portfolio value` row, preferences, and account actions. Tester buttons keep their own identifiers; the parent tester container does not take `profile-tester`.

## Consequences

- `EntitlementState.Plan` adds `standardMonthly`. Monthly and Annual both hold 10 watches. Premium remains a tester-only unlimited plan so older stores still decode.
- `CollectorPreferences` persists haptics, currency, appearance, and mock sign-in state on the local store.
- `WatchAppTests` covers the new catalog cents, onboarding options, personalizing duration, and Profile preferences. `WatchAppUITests` asserts `$9.99/mo`, `$19.99/mo`, rescue `$6.49/mo`, and `Free plan` / `Annual plan rescue`.
- Decision 0005 remains the historical record of the first `PricingCatalog`. Pass 2B list and rescue amounts supersede those Standard / Premium figures.
