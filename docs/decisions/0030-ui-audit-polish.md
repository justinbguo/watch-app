# 0030. Dark-mode and Light-mode UI audit polish

Date: 2026-12-22

## Status

Accepted

## Context

A Dark-mode and Light-mode walkthrough found eight surfaces that still failed TimeBox taste: bulky onboarding benefit cards, duplicated paywall copy without a quiet Monthly anchor, stacked Collection actions, a truncated catalog label, noisy Watch Detail metadata, neon-green wishlist placeholders with centered two-row titles, small Feed watch art, and a tall Edit Profile bio void. iOS 26 also overwrites child accessibility identifiers when a parent container carries its own identifier.

## Decision

- Compact the welcome value props into single-line benefit rows so Get Started and Explore Demo Collection stay above the fold.
- Keep one paywall subtitle, a bare close `xmark`, Annual selected on a recessed emerald wash, and Monthly as a quiet `$19.99/mo` anchor. The trial CTA owns the bottom.
- Pair Collection `Add Watch` and `Share` on one row. Search and the cycling view-mode icon stay bare with trailing separation.
- Rename the camera catalog path to `Browse`, enlarge the viewfinder, and keep Photos and Flip as bare icons.
- Pair Watch Detail identity with price and delta. Move Box, Papers, and Reference match into Details. Keep one quiet `Estimated market value` caption under the chart.
- Wishlist discovery cards use photoreal PNGs or a titanium silhouette, left-aligned `Brand Model`, and model-only titles on brand tabs.
- Feed posts stage a larger watch in a radial studio card, drop the `Wrist shot` placeholder, and keep overflow / Message icons bare and neutral.
- Edit Profile is a compact custom pop-up with a 3-line bio, character count, bare dismiss, and Save profile under the fields.
- Container and stage accessibility identifiers live on `AccessibilityStageMarker` 1×1 siblings.

## Consequences

- `WatchAppTests` grows to 160 with discovery-title, brand-tab prefix, and accessibility-marker coverage.
- `WatchAppUITests` still has 23 journeys. Brand and Wishlist tab scrolling uses on-screen tab frames instead of a 1×1 marker frame. Edit Profile is asserted by title, not a navigation bar.
- Later UI work must keep Monthly on the primary paywall, Wishlist titles left-aligned, and container identifiers off parent stacks.
