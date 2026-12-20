# Wishlist

## Sub-features

- Empty state: "Find your next watch", with the action "Show a recommendation".
- Recommendation: the action adds a sample item (`addWishlistSample`) and emits `wishlist_added`. The list then replaces the empty state.

## How to get to it (user POV)

Tap the "Wishlist" tab (heart icon).

## Driving it with XCUITest

```swift
app.tabBars.buttons["Wishlist"].tap()
XCTAssertTrue(app.navigationBars["Wishlist"].waitForExistence(timeout: 5))
XCTAssertTrue(app.staticTexts["Find your next watch"].exists)
// Add a sample recommendation:
app.buttons["Show a recommendation"].tap()
XCTAssertTrue(app.staticTexts["Find your next watch"].waitForNonExistence(timeout: 2))
```

Not yet in the test target.

## Gotchas

- The empty-state button is a `PrimaryButton`. If its label does not show up as a button, query `app.buttons` for the title text.
