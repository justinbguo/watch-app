# 0021. Pass 5B Collection view switcher, Add Watch, and share card

Date: 2026-12-22

## Status

Accepted

## Context

Collection only showed list rows. Add Watch was a standard primary bar. Collectors had no way to share a collection snapshot, and the app had no reusable custom pop-up for later Pass 5 work.

## Decision

- Persist `CollectionViewMode` (`list`, `twoColumn`, `threeColumn`) in `@AppStorage`. The Collection watch-list header keeps sort, search, and a compact Soft Enamel switcher. Layout changes use `AppTheme.Motion.morph` and `Haptics.selection()`.
- Two-column and three-column cards stay equal height, borderless, and artwork-forward. Three-column cards use 82 pt transparent watch PNGs, a concise model title, and a JetBrains Mono value.
- Keep Pass 5A Add rules: bare `plus`, emerald Soft Enamel Bevel, centered icon + `Add Watch`. Add a restrained shimmer and `Haptics.success()` so the CTA feels celebratory without a one-off fill.
- Show `Share your collection` under Add Watch when the collection has at least one watch. Open `CustomPopupOverlay` instead of a native sheet. The pop-up hosts `CollectionShareCardView` with TimeBox branding, total value, watch count, a hide-values toggle, and Share. `CollectionShareRenderer` writes a `@3x` PNG through `ImageRenderer` and `ShareLink` presents the system share sheet.
- Empty collections hide the share action. `-UITestMode` resets the view mode to list so existing `watch-row-<brand>` journeys stay deterministic.

## Consequences

- `CustomPopupOverlay` is the shared pop-up primitive for later passes.
- `WatchAppTests` grows to 126 with view-mode cycling / persistence and share-renderer coverage for 1, 3, and 6+ watches, values shown and hidden.
- `WatchAppUITests` grows to 22 with three-column switching and share pop-up open / dismiss journeys.
