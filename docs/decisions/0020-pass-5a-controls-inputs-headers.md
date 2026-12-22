# 0020. Pass 5A controls, inputs, headers, and Confirm Watch

Date: 2026-12-22

## Status

Accepted

## Context

A Simulator walkthrough found Add buttons with a circular well around `plus`, green-tinted input fills, redundant chrome titles, editable Confirm Watch identity fields, a Confirm Watch hero that showed the collection total instead of the watch value, tiny watch thumbnails, duplicate Wishlist Add buttons, and wear-log UI that no longer belongs in the product.

## Decision

- Render a bare `plus` on every Add button. Keep Soft Enamel Bevel fills, press physics, and icon wells on non-Add actions such as Edit, Delete, and Upgrade.
- Centralize text inputs in `watchInputField()` / `watchSearchField()`: white surface and soft shadow in Light mode, elevated card surface in Dark mode, no green tint, no harsh resting border.
- Strip redundant titles: `Your first watch`, Watch Detail `Watch` and `Value over time`, Profile `Your Profile`, and Wishlist Detail `Wishlist`.
- Remove Wear log, `Log wear today`, Profile Total wears, and the daily wear reminder. Keep `wearLogs` Codable decoding so existing `store.json` files still load.
- Show one Wishlist Add control per state: empty uses `wishlist-empty-add`; a filled list uses header `wishlist-add`.
- After a catalog or photo match, Confirm Watch displays Brand, Model, Reference, and Estimated value as read-only facts. Only Purchase price and Notes stay editable. Manual entry with no catalog match keeps identity fields editable. The hero value is the watch estimate, not the collection total.
- Scale transparent watch artwork: 72 pt rows, 120 pt catalog cards, 108 pt Confirm Watch, 248 pt detail heroes.
- Add `AppTheme.Motion.snappy`, `morph`, and `reveal` springs and apply them to tabs, filters, search, catalog drill-in, and list updates.

## Consequences

- `WatchAppTests` grows to 119 with Confirm Watch presentation, motion tokens, bare Add glyphs, larger artwork tokens, and wear-log decode coverage.
- `WatchAppUITests` grows to 20 with Confirm Watch read-only / manual journeys and Wishlist single-Add assertions.
- Later Pass 5 work can still change Collection layout, camera-first add, custom pop-ups, and messaging without undoing these control and header rules.
