# Profile

## Sub-features

- Header: circular avatar, display name, handle, plan label (`profile-membership-copy`: `Free plan`, `Monthly plan`, `Annual plan`, or `Annual plan rescue`), and an `Upgrade` pill (`profile-upgrade`) that opens the paywall in a custom pop-up. There is no `Your Profile` title. `tab-header-profile` stays on this summary row. Edit Profile opens `profile-edit-popup`.
- Your account: mock `Continue with Apple` and `Continue with Google` rows with leading marks, plus the Terms and Privacy caption. Scroll clearance keeps tester controls above the floating tab bar.
- Collection: icon-led rows for watches, a single `Portfolio value` row, and friends invited `X/3`. The Portfolio value subtitle reads `Sample data` only when the collection has at least one watch.
- Preferences: Haptics toggle, Currency (`USD`), Appearance (`System`), and Restore Purchases.
- Account: View public profile (`profile-public`), Edit Profile (rejects a taken handle with `profile-edit-handle-error`), Blocked Users, and Delete Account with a two-step confirmation that wipes local state and returns to the onboarding hook.
- Tester controls: feed lock switcher, `tester-feed-activity` (simulated likes and comments), Monthly / Annual / rescue tier switcher, Load Demo Collection, Reset to Onboarding. Identifiers stay on each button (`tester-load-demo`, `tester-feed-3`).

## How to get to it (user POV)

Tap the "Profile" tab (person icon).

## Driving it with XCUITest

```swift
app.buttons["tab-profile"].tap()
XCTAssertTrue(app.descendants(matching: .any)["tab-header-profile"].waitForExistence(timeout: 5))
XCTAssertTrue(app.staticTexts["Free plan"].waitForExistence(timeout: 5))
app.buttons["profile-edit"].tap()
XCTAssertTrue(app.staticTexts["Edit Profile"].waitForExistence(timeout: 5))
app.buttons["profile-save"].tap()
app.buttons["profile-delete-account"].tap()
app.alerts.buttons["Continue"].tap()
app.alerts.buttons["Delete Account"].tap()
XCTAssertTrue(app.staticTexts["See what your collection is worth"].waitForExistence(timeout: 5))
```

Covered by `testProfileStatsEditAndDeleteAccount` and `testPublicProfileFromProfileTab`. `testPrimaryPaywallDismissShowsRescueThenContinueFree` opens the paywall from `profile-upgrade`. `testCaptureTenCoreScreens` walks the 10 MVP screens for visual proof.

## Gotchas

- A fresh local profile name is "Collector" and the handle is `@collector`.
- Tester controls sit at the bottom of the Profile scroll view. Swipe up before tapping `tester-feed-3`. Do not look for a parent `profile-tester` identifier.
- Delete Account needs both confirmation alerts. The first uses Continue; the second uses Delete Account.
- Edit Profile lives in the Account section as `profile-edit`.
