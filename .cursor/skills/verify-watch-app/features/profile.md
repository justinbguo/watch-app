# Profile

## Sub-features

- Header: display name, handle, subscription tier (`Free`, `Standard`, `Premium`, or a rescue label), and Edit Profile.
- Grouped rows: watch count, portfolio value, total wears, friends invited `X/3`, collection value, P&L, and the privacy line.
- Membership: `Free · up to 3 watches`, `Standard · $10/mo · billed $120/year · up to 10 watches`, `Premium · $30/mo · billed $360/year · unlimited`, or the matching rescue copy (`Standard rescue · $6.50/mo · billed $78/year · up to 10 watches`), plus View plans and Restore Purchases.
- Collecting goal: saved onboarding answers for watches owned, favorite makers, typical price, and this year's target.
- Settings: daily wear reminder toggle, Blocked Users, and Delete Account with a two-step confirmation that wipes local state and returns to the onboarding hook.
- Tester controls: feed lock switcher, list-price and 35%-off rescue tier switcher, Load Demo Collection, Reset to Onboarding.

## How to get to it (user POV)

Tap the "Profile" tab (person icon).

## Driving it with XCUITest

```swift
app.buttons["tab-profile"].tap()
XCTAssertTrue(app.descendants(matching: .any)["tab-header-profile"].waitForExistence(timeout: 5))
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
