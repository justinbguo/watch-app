# 0046. Wishlist opens the shared Watch Detail page

Date: 2026-12-24

## Status

Accepted. Supersedes the card tap, saved pop-up, saved count, and header `plus` in 0029.

## Context

Tapping an unsaved Wishlist card saved it, so a collector could not look at a watch first. Saved cards opened a small pop-up with only a target price. The saved count repeated the `Saved (N)` tab. The saved toast sat too far above the tab bar.

## Decision

- `WatchDetailPage` owns the header, stage, sheet, price, chart, and timeframes. `WatchProfileView` and `WishlistDetailView` supply the header icons and the content below the chart.
- A Wishlist card opens the page. Only the heart saves or removes.
- Hearts are 22 pt in `textPrimary`: outline when unsaved, filled when saved. On the green stage they use `WatchStage.ink`.
- The page edits target price and notes. The save button is pinned, and shows only when the watch is unsaved or edited.
- The toast sits 12 pt above the tab bar. It offers `Set target` after a save and `Undo` after a removal. `Undo` restores the target and notes.
- Remove the header count, the header `plus`, and the catalog pop-up behind it.
- Move to Collection uses the catalog market value as the new watch's estimate. It used the target price before, so a low target lowered the Collection total.
- Pop-ups over a pushed page must not contain a `NavigationStack`. A nested stack pops the outer one.

## Consequences

- A watch outside the catalog can no longer be added to Wishlist. Saved custom watches still open, without a price or chart.
- Wishlist gain follows the selected timeframe. Collection gain stays measured from cost.
