# 0028. Collection layout, unclipped pills, and bare button icons

Date: 2026-12-22

## Status

Accepted

## Context

A physical iPhone walkthrough found three Collection defects and one standing button rule. The three-button view switcher crowded the sort row until `Recently Added` clipped. The selected sort pill's emerald glow was hard-clipped by the horizontal `ScrollView` into a rectangular box. The portfolio value sat on top of the status-bar clock. Share Collection `Hide values` and `Share` still drew circular wells around their icons.

## Decision

- Replace the three Collection view-mode buttons with one bare icon button (`collection-view-switcher`) that cycles list → two-column → three-column → list, swaps its icon to the current mode, and announces the current and next mode. The glyph has no circular well.
- Keep `Value`, `Gain/Loss`, and `Recently Added` fully visible. Sort pills use a plain row when they fit and a non-clipping horizontal fallback on ultra-narrow widths. Compact pills use a tighter glow that hugs the capsule.
- Keep Collection, Wishlist, Feed, and Profile on the system top safe area used by `main`. Do not wrap tab roots in a `GeometryReader` or extra safe-area padding modifier; those wrappers push content down and remove `FloatingIconTabBar` from the hierarchy.
- Remove circular wells from every labeled button. `SoftEnamelLabel` always draws a bare SF Symbol beside the label.
- Hide scroll indicators on `ScrollView` and `List` containers.

## Consequences

- `WatchAppTests` grows to 134 with cycling accessibility coverage and bare-icon button assertions, on top of the onboarding layout tests from `0024`.
- `WatchAppUITests` drives view modes through `collection-view-switcher` instead of three separate mode buttons.
- Future button work must keep icons bare. Future Collection chrome must keep sort labels and pill glow unclipped, and must keep the portfolio value below the status bar.
