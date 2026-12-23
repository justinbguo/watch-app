# 0031. Collection sort, Feed header, Watch Detail back, and Wishlist titles

Date: 2026-12-22

## Status

Accepted

## Context

iPhone 17 Pro Simulator screenshots from the UI audit polish pass found four remaining visual defects: the Collection `Brand` sort pill collided with the Search icon, the Feed subtitle clipped under the `Feed` header, Watch Detail drew the back chevron inside a circular well, and two-column Wishlist cards truncated long `Brand Model` titles.

## Decision

- Lay out the Collection sort row as a leading clipped horizontal pill strip and a trailing sibling pair of bare Search and view-mode icons.
- Remove the Feed `Wrist shots from people you follow` subtitle so the first post sits cleanly under the `Feed` header.
- Hide the Watch Detail navigation bar and draw a bare `chevron.left` with a 44 pt hit target, so the back icon never sits in a circular well. Keep edge-swipe back.
- Step Wishlist discovery and saved card titles to 14 pt Helvetica Semibold, allow two tight left-aligned lines in a fixed-height slot, and keep model-only titles on brand-filtered tabs. Current listing titles are unbolded Inter Regular; see `0032-editorial-ui-and-share-poster-editor.md` and `0033-inter-typography.md`.

## Consequences

- `WatchAppTests` stays at 160. The Wishlist card-height token assertion moves from 214 to 232.
- `WatchAppUITests` stays at 23. The unlocked Feed journey asserts `tab-header-feed` instead of the removed subtitle. The screenshot journey returns from Watch Detail with `watch-detail-back`.
- Later Collection work must keep Search and the view-mode icon outside the sort `ScrollView`. Wishlist cards must keep the two-line title slot so equal-height grids stay aligned.
