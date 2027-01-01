# 0094. Instrument Serif display type and SemiBold headers

Date: 2026-12-31
Status: Accepted

## Context

TimeBox headers used Inter Bold, and the Collection portfolio total used JetBrains Mono. The chosen pairing keeps Inter for language, moves headers to SemiBold, and uses Instrument Serif Regular only on the paywall headline and the big Collection total.

## Decision

- Bundle official Instrument Serif Regular from the Google Fonts `ofl/instrumentserif` files as `InstrumentSerif-Regular.ttf`, register it in `UIAppFonts`, and ship `InstrumentSerif-OFL.txt` beside the existing Inter and JetBrains Mono OFL notices.
- Route that face through `AppTheme.Typography.instrumentSerif(size:relativeTo:)`. Use it only for `paywallHeadline` (32 pt), the rescue `Before you go` headline, `paywallDisplay` (`50% off`, 80 pt), and `collectionTotal` (48 pt).
- Keep the locked Collection total blur and the small lock glyph. Other prices, including Watch Detail, stay on JetBrains Mono.
- Change `display`, `largeTitle`, `title`, and `stepTitle` from Inter Bold to Inter SemiBold so onboarding headlines, tab and screen titles, section headers, pop-up titles, empty states, and watch names used as titles follow the central tokens.
- Leave body weights, button labels, and JetBrains Mono metrics unchanged. Keep `Inter-Bold` bundled for the Google mark.
- Add a Settings `Font licenses` row that shows the bundled OFL notices.

## Consequences

- `WatchArtworkAssetTests` checks that Instrument Serif Regular loads.
- Instrument Serif has no tabular figures, so the Collection total uses proportional digits and can shift slightly while the chart is scrubbed.
- `DESIGN.md`, agent rules, and living docs now treat Inter SemiBold headers plus the two Instrument Serif surfaces as the type source of truth.
- This decision supersedes the Inter Bold header weights in `0033-inter-typography.md`.
