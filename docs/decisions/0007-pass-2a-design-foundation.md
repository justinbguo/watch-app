# 0007. Pass 2A design foundation: mono type, borderless artwork, and a custom tab shell

Date: 2026-12-20

## Status

Accepted

## Context

Segments 1–4 landed adaptive `AppTheme`, Helvetica type, collectible artwork, onboarding, paywalls, and the Robinhood-style Collection chart. Remaining chrome issues were systemic: numeric type still used Helvetica, watch PNGs sat in boxed tiles, small eyebrow labels competed with headlines, native `TabView` peeked under `FloatingIconTabBar`, and Wishlist add mixed catalog picks with a long form.

## Decision

- Bundle OFL `JetBrainsMono-Medium.ttf` and `JetBrainsMono-Bold.ttf` under `apps/ios/WatchApp/Resources/Fonts/`, register them in `UIAppFonts`, and expose `AppTheme.Typography.mono(size:weight:)` with a system monospaced fallback.
- Centralize tracking in `AppTheme.Tracking`: hero `-1.1`, numeric `-0.4`, headline `-0.3`, tight `-0.2`. Helvetica stays on headlines and body copy. JetBrains Mono plus tabular digits covers portfolio balances, prices, deltas, and references. Current language type is Inter; see `0033-inter-typography.md`.
- `WatchArtworkView` defaults to a clear background with no border, box, or inner rounded tile so transparent collectible PNGs sit on the Light or Dark surface.
- Tab roots use a compact `TabScreenHeader` with the screen title and `Add` / `Post` on the same row. Native navigation titles stay on pushed detail and sheet screens.
- `RootTabView` keeps each tab's `NavigationStack` mounted in a state-driven `ZStack` so SwiftUI never creates a `UITabBar`. Scrollable tabs keep bottom clearance above `FloatingIconTabBar`.
- Collection rows use `WatchNameFormatting.displayModel(brand:model:)` so a model that already starts with the brand does not repeat the prefix.
- Wishlist add is two steps: a borderless catalog picker, then a compact sheet for target price and notes. `Add custom watch` remains the fallback.

## Consequences

- `WatchAppTests` grows by typography/tracking coverage, brand-prefix display tests, and two-step wishlist flow tests.
- UI tests select tab roots by `tab-header-*` identifiers because those screens no longer use a system navigation title.
- Later visual passes can restyle tokens and artwork without restoring boxed watch tiles or a native tab bar.
