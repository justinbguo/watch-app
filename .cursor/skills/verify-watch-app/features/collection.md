# Collection

## Sub-features

- Empty state: "See what your collection is worth", with an "Add a watch" action.
- Add a watch: the toolbar "Add" button (accessibility label "Add a watch") adds a sample watch with an estimated value of $8,450.
- Portfolio header: "Portfolio value", a "Sample data" badge, cost, and P&L.
- Watch list: rows with the watch name and latest value. Tapping a row opens the watch detail screen, titled "Watch".

## How to get to it (user POV)

Launch the app. The Collection tab is selected by default.

## Driving it with XCUITest

```swift
app.tabBars.buttons["Collection"].tap()
XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
// Empty state:
XCTAssertTrue(app.staticTexts["See what your collection is worth"].exists)
// Add a sample watch:
app.buttons["Add a watch"].tap()
XCTAssertTrue(app.staticTexts["Portfolio value"].waitForExistence(timeout: 5))
```

Not yet in the test target. Add a test method before you claim a change here works.

## Gotchas

- Adding a watch emits `watch_added` through `print` in DEBUG only. Nothing checks it in UI tests.
- The "Add a watch" label appears on the toolbar button and on the empty-state action. Use the toolbar button when both are on screen.
