# 0009. Pass 3A: borderless tactile surfaces, icon-first chrome, and Wishlist profile

Date: 2026-12-20

## Status

Accepted

## Context

Pass 2B finished onboarding marks, Monthly vs Annual paywall anchoring, and an icon-led Profile. Remaining chrome still outlined resting cards, used text-only Close / Add / Post actions, stacked Watch Detail brand and model, and put Move / Edit / Delete on every Wishlist row. Four Pass 2 visual bugs also remained: a missing Omega brand line risk on Speedmaster, Google `G` sitting on the trailing edge, Profile content colliding with the floating tab bar, and faint single-select radio circles.

## Decision

- Resting cards, rows, and containers have no stroked borders. Light surfaces are `#FFFFFF` on `#F4F5F3`. Dark surfaces are `#131A16` on `#0B100D`. Shared `tactileCard` / `tactileOption` modifiers add a soft bottom lip and shadow. A `#006039` / `#3DDC97` border appears only on the selected state.
- Screen titles and section headers use `AppTheme.Tracking.title` at `-0.6` pt.
- Buttons are icon-first. Close is an `xmark` (`CloseIconButton`). Tab headers use `plus` + `Add` and `square.and.pencil` + `Post`.
- The primary paywall drops `Not now`. Top-right `X` (`paywall-close`) opens the 35%-off rescue once per session. Rescue `X` (`rescue-close`) continues free. The Annual `Save 50%` pill uses `fixedSize` and `lineLimit(1)`.
- Watch Detail shows Brand + Model on one line.
- Wishlist list cards stay scannable. Tapping a row opens `WishlistDetailView`, which owns Move to Collection, Edit, and Delete.
- Collection rows always render the brand line. Profile Continue with Google puts the `G` mark on the leading edge. Tab clearance rises to 168 pt. Single-select onboarding rows use a 2 pt radio ring in `textSecondary` / accent so the indicator stays visible in Light and Dark mode.

## Consequences

- Permanent rules in `.cursor/rules/watchapp-design-and-engineering.mdc` now encode zero resting borders, title tracking, icon-first buttons, single-line detail titles, and Wishlist profile abstraction.
- `WatchAppTests` grows to 82 with title-tracking, tab-bar clearance, Speedmaster brand, and single-line title coverage.
- `WatchAppUITests` dismisses the paywall with `paywall-close` / `rescue-close` and opens Wishlist actions through the detail screen.
