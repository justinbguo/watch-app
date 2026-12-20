# 0006. Robinhood-style portfolio chart and grouped chrome

Date: 2026-12-20

## Status

Accepted

## Context

Segments 1–3 landed adaptive `AppTheme`, collectible artwork, data-driven onboarding, and the `$/mo` plus rescue paywall. Collection still used a boxed chart with axes, and Profile stacked nested cards. The last overhaul segment needs a restrained portfolio header and quieter native rows without changing the local-first data model.

## Decision

- Collection leads with a hero portfolio balance, one delta line (`+$X,XXX (+X.X%)` plus a sentence-case range label), and a full-bleed line chart. The chart has no grid, no axis labels, a subtle gradient under the stroke, and a dotted baseline. Pass 2A sets the hero balance in JetBrains Mono with `AppTheme.Tracking.hero`.
- Chart stroke uses `#006039` in Light mode and emerald `#3DDC97` in Dark mode. A down range uses the negative token.
- Drag-to-scrub updates the hero value and date, and fires `Haptics.selection()` when the nearest point changes. Range pills stay `1M` `3M` `6M` `1Y` `ALL`.
- `PortfolioChartFormatting` owns range labels, delta copy, scrub index mapping, and negative-range detection so unit tests can cover the header without driving the gesture.
- Profile, Collection, and Wishlist drop nested bordered cards for grouped rows, hairline dividers, and larger `WatchArtworkView` artwork. Profile also shows membership or rescue status and the saved onboarding collecting goal.
- Scrollable tabs keep bottom clearance above `FloatingIconTabBar`. Headers stay in sentence case. Invite codes may still render uppercase because they are reference codes.

## Consequences

- `WatchAppTests` grows by chart formatting coverage inside `PortfolioAggregatorTests`.
- UI tests still tap `portfolio-range-*` and now also assert the hero value and `Past year` label.
- Later price-source work can swap sample series without changing the chart chrome.
