# Profile

## Sub-features

- Header card: display name (default "Collector"), optional bio, and the entitlement tier, capitalized ("Free" for new users).
- Collection value card: "Collection value", a "Sample data" badge, value, P&L, and the privacy line. The line reads "Private by default. Only you can see value and P&L." unless `showCollectionValue` is on.
- Collection list: "Watches you add appear here." when empty.

## How to get to it (user POV)

Tap the "Profile" tab (person icon).

## Driving it with XCUITest

```swift
app.tabBars.buttons["Profile"].tap()
XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
XCTAssertTrue(app.staticTexts["Collection value"].exists)
XCTAssertTrue(app.staticTexts["Private by default. Only you can see value and P&L."].exists)
```

Not yet in the test target. The privacy line is the check that matters most: value stays private unless the user opts in.

## Gotchas

- The stub profile name and tier come from `Profile.stub` and `Entitlement.stub`. Assert on the copy, not on a name that may change.
