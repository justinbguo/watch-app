# Wishlist

## Sub-features

- Empty state: "Collect the watches you want", with the action "Add a wishlist item" (`wishlist-empty-add`). The header `Add` pill is hidden while the list is empty.
- Ranked rows: shared `WatchListRow` with rank, 72×72 artwork, single-line Brand + Model, reference, and target price. Move to Collection, Edit, and Delete live on the detail screen. A filled Wishlist shows header `wishlist-add` only.
- Detail: tapping `wishlist-row-<brand>` opens `WishlistDetailView` (`wishlist-detail-name`). Actions are `move-to-collection-<brand>`, `wishlist-edit-<brand>`, and `wishlist-delete-<brand>`.
- Add flow: custom pop-up with headerless brand-segmented catalog, `wishlist-catalog-search`, All-tab brand groups, line cards (`catalog-line-grand-seiko-snowflake`), and reference rows (`wishlist-catalog-<id>`). Tapping a reference advances in the same pop-up to target price, notes, and `wishlist-save`. `wishlist-add-custom` is the fallback for watches outside the catalog.
- Reorder: when more than one item is present, Reorder persist `rank`.
- Move to Collection: confirmation pop-up prefilled with the target price, box/papers, and purchase date. The move checks the entitlement cap. On success the item leaves Wishlist and appears in Collection.

## How to get to it (user POV)

Tap the "Wishlist" tab (heart icon).

## Driving it with XCUITest

```swift
app.buttons["tab-wishlist"].tap()
XCTAssertTrue(app.descendants(matching: .any)["tab-header-wishlist"].waitForExistence(timeout: 5))
XCTAssertTrue(app.staticTexts["Collect the watches you want"].exists)
app.buttons["wishlist-empty-add"].tap()
// Drag brand-segment-tabs until brand-tab-Grand-Seiko's frame sits inside the strip, then tap.
app.buttons["brand-tab-Grand-Seiko"].tap()
app.buttons["catalog-line-grand-seiko-snowflake"].tap()
app.buttons["wishlist-catalog-grand-seiko-snowflake"].tap()
app.buttons["wishlist-save"].tap()
app.descendants(matching: .any)["wishlist-row-Grand Seiko"].tap()
app.buttons["move-to-collection-Grand Seiko"].tap()
app.buttons["move-confirm"].tap()
```

Covered by `testWishlistAddAndMoveToCollection`, `testEmptyCollectionAndWishlistShowPrompts`, and `testFreeCapOnWishlistMoveKeepsItem`.

## Gotchas

- Adding a wishlist item emits `wishlist_added`. A successful move emits `wishlist_moved_to_collection` and `watch_added`. UI tests do not assert events.
- If Collection is already at the plan cap, Move to Collection opens the paywall and the wishlist item stays. Dismiss with `paywall-close`, then `rescue-close`.
- A demo collection is not at the Free cap. Moving a wishlist item onto demo watches replaces the sample collection with that owned watch.
- `brand-tab-Grand-Seiko` starts off the right edge on iPhone-width screens. Drag `brand-segment-tabs` until the tab frame sits inside the strip. Do not query `isHittable` while the tab is off-screen.
- Rank is a client-only field. `wishlist_items` in `0001_initial_schema.sql` has no rank column.
