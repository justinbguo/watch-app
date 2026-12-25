# Wishlist

## Sub-features

- Always-alive discovery: header `Wishlist` (`tab-header-wishlist`) and bare search (`wishlist-search-button`). No barren empty state.
- Tabs (`wishlist-discovery-tabs`): Matte Chalk `wishlist-tab-For-you` (default), `wishlist-tab-All`, brand tabs such as `wishlist-tab-Grand-Seiko`, and `wishlist-tab-Saved` after the first save.
- `For you` shows 10 recommended catalog watches. Discovery cards use portrait-square studio tiles (~1:1.08) with watch PNGs filling about 94–96% of the tile height and floating single-line `Brand Model` titles that truncate with an ellipsis and `wishlist-discover-<catalog-id>` (for example `wishlist-discover-grand-seiko-snowflake`). Brand tabs omit the maker prefix. Tapping a card opens the detail page.
- Hearts: `wishlist-heart-<catalog-id>` and, on Saved, `wishlist-row-heart-<brand>`. Saving shows `wishlist-toast` with `wishlist-set-target`, which opens the page with the target field active. Removing shows `wishlist-undo-remove`.
- Saved grid: `wishlist-saved-grid` and `wishlist-row-<brand>`.
- Detail page: `watch-detail-name`, `watch-detail-back`, `wishlist-detail-heart`, `wishlist-price`, `wishlist-target-caption`, `wishlist-notes`, `wishlist-save` (only when unsaved or edited), and `move-to-collection-<brand>` (only when saved).
- Move to Collection: confirmation pop-up prefilled with the target price, box/papers, and purchase date. The move checks the entitlement cap. On success the item leaves Wishlist and appears in Collection.

## How to get to it (user POV)

Tap the "Wishlist" tab (heart icon). Browse `For you` or a brand, then tap a heart to save a watch or tap the card to open it.

## Driving it with XCUITest

```swift
app.buttons["tab-wishlist"].tap()
XCTAssertTrue(app.descendants(matching: .any)["tab-header-wishlist"].waitForExistence(timeout: 5))
XCTAssertTrue(app.buttons["wishlist-tab-For-you"].waitForExistence(timeout: 5))
// Drag wishlist-discovery-tabs until wishlist-tab-Grand-Seiko sits inside the strip, then tap.
app.buttons["wishlist-tab-Grand-Seiko"].tap()
app.buttons["wishlist-heart-grand-seiko-snowflake"].tap()
app.buttons["wishlist-tab-Saved"].tap()
app.descendants(matching: .any)["wishlist-row-Grand Seiko"].tap()
// Swipe up until the button is hittable.
app.buttons["move-to-collection-Grand Seiko"].tap()
app.buttons["move-confirm"].tap()
```

Covered by `testWishlistAddAndMoveToCollection`, `testEmptyCollectionAndWishlistShowPrompts`, `testFreeCapOnWishlistMoveKeepsItem`, `testWishlistHeartSavesAndDetailEditsTarget`, and `testWishlistDetailSavesAnUnsavedWatch`.

## Gotchas

- Opening the page emits `wishlist_detail_viewed`. Adding a wishlist item emits `wishlist_added`. A successful move emits `wishlist_moved_to_collection` and `watch_added`. UI tests do not assert events.
- If Collection is already at the plan cap, Move to Collection opens the paywall and the wishlist item stays. Dismiss with `paywall-close`, then `rescue-close`.
- A demo collection is not at the Free cap. Moving a wishlist item onto demo watches replaces the sample collection with that owned watch.
- `wishlist-tab-Grand-Seiko` starts off the right edge on iPhone-width screens. Drag `wishlist-discovery-tabs` until the tab frame sits inside the strip. Do not query `isHittable` while the tab is off-screen.
- Rank is a client-only field. `wishlist_items` in `0001_initial_schema.sql` has no rank column.
