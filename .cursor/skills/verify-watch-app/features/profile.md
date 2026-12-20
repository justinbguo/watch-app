# Profile

## Sub-features

- Header: display name, handle, subscription tier pill (`Free`, `Standard`, `Premium`), and Edit Profile.
- Stats: watch count, portfolio value, total wears, friends invited `X/3`.
- Collection value card: "Collection value", a "Sample data" badge, value, P&L, and the privacy line.
- Subscription: `Free · up to 3 watches`, `Standard · $120/yr · up to 10 watches`, or `Premium · $360/yr · unlimited`, plus View plans and Restore Purchases.
- Settings: daily wear reminder toggle, Blocked Users, and Delete Account with a two-step confirmation that wipes local state and returns to the onboarding hook.
- Tester / Demo Controls: feed lock switcher, tier switcher, Load Demo Collection, Reset to Onboarding.

## How to get to it (user POV)

Tap the "Profile" tab (person icon).

## Driving it with XCUITest

```swift
app.tabBars.buttons["Profile"].tap()
XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
app.buttons["profile-edit"].tap()
app.buttons["profile-save"].tap()
app.buttons["profile-delete-account"].tap()
app.alerts.buttons["Continue"].tap()
app.alerts.buttons["Delete Account"].tap()
XCTAssertTrue(app.staticTexts["See what your collection is worth"].waitForExistence(timeout: 5))
```

Covered by `testProfileStatsEditAndDeleteAccount`. The privacy line remains: value stays private unless the user opts in. `testCaptureTenCoreScreens` walks the 10 MVP screens for visual proof.

## Gotchas

- A fresh local profile name is "Collector" and the handle is `@collector`.
- Tester controls sit at the bottom of the Profile scroll view. Swipe up before tapping `tester-feed-3`.
- Delete Account needs both confirmation alerts. The first uses Continue; the second uses Delete Account.
