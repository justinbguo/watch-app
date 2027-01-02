# 0099 — Equal watch names and restrained serif

Date: 2027-01-01
Status: Accepted

## Context

The collector rejected the small-brand/large-model split and the broad use of Instrument Serif in decision 0098, especially watch names and post headers.

## Decision

Present Brand + Model as one Inter title with equal family, size, weight and color. Shared identity and grid-caption primitives own this across scan, watch details, Collection, Wishlist and profiles. Names wrap naturally; grid captions keep two equal-height lines. Keep natural case.

Use Inter for ordinary page titles, onboarding steps, watch names, Feed headers, Profile statistics, Leaderboard rank and non-portfolio hero values. Instrument Serif is an accent reserved for the Collection total and paywall headlines/offer. Compact evidence and references retain JetBrains Mono. Existing colors, spacing, artwork and scan/pricing behavior stay in place. No dependencies, schema changes or new analytics events are needed for this typography correction.

## Verification

Run WatchAppTests, the core-screen captures, paid scan/save, and large-text capture/identification/paywall journeys. Inspect real Light/Dark screenshots for full names, wrapping, grid captions, header balance and reachable actions.

Verified on iPhone 17 Pro: 350 unit tests completed with two opt-in skips and no failures; core tabs, paid scan/save in Light and Dark, large-text scan/paywall, and matched confirmation journeys all passed. Reviewed exported screenshots for unified watch names, Feed headers, grid captions, paid estimates and large-text wrapping. The confirmation header also uses one combined Brand + Model title.
