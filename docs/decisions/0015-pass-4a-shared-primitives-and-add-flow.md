# 0015. Pass 4A shared primitives, Collection landing, and headerless add

Date: 2026-12-21

## Status

Accepted

## Context

Collection rows truncated prices when model names ran long, reference type scaled per row, and selected sort / range pills used tall stroked outlines. The Collection title, Sample data line, and tall search field pushed the first watch down the screen. Add Watch and Wishlist add used separate catalog lists with navigation titles.

Pass 4A needs reusable primitives so later surfaces, including Feed messaging, can share the same tokens and rows.

## Decision

- Put `CompactFilterPill`, `PillSelectorRow`, `WatchListRow`, `BrandSegmentTabs`, `BottomSearchDock`, `CatalogLineCard`, `DemoPill`, and `AddWatchActionBar` in `apps/ios/WatchApp/DesignSystem/Primitives.swift`.
- Invert selected pills to `#006039` fill and white type. Drop stroked pill outlines.
- Share `WatchListRow` across Collection and Wishlist: 52×52 artwork, 15 pt semibold Brand + Model, fixed JetBrains Mono 12 pt reference, non-truncating trailing values, 12 pt vertical padding.
- Remove the Collection title header. Start on portfolio value and chart. Do not add a scroll-collapse pinned header.
- Place a full-width `Add Watch` bar under the range pills. Tuck demo labeling into a `Demo` pill and tuck search behind an icon inline with sort pills.
- Open Collection and Wishlist add as a headerless sheet: `BrandSegmentTabs`, 2-column model-line grid, reference drill-in, and `BottomSearchDock` with camera, search, and dismiss.
- Expand the add catalog in `WatchCatalog` while keeping the fourteen bundled collectible PNGs as the artwork source of truth.
- Ship a `#006039` `UILaunchScreen` and `SplashOverlay` with the Soft Tuck cube. Hold about 0.6 s, then fade into the app. Skip the overlay in `-UITestMode`.

## Consequences

- Collection, Wishlist, and the add flow share one visual language and one set of identifiers.
- Living docs and verification selectors no longer expect a `Collection` header or the old stroked range / sort pills.
- Extra catalog references reuse line artwork when a bundled PNG exists and fall back to the generic watch mark otherwise.
