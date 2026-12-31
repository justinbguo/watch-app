# Profile

## Sub-features

- Header: avatar, display name, handle, a quiet `Pro` label (`profile-pro-badge`) on paid Monthly, Annual, and Lifetime plans, bio, and `profile-settings` (gear). `tab-header-profile` stays on this row. There is no `Your Profile` title.
- Counts: `profile-post-count`, `profile-followers`, `profile-following`. The last two open the follow list.
- Rank: `profile-rank` switches to the Leaderboard tab.
- Today's watch: `profile-wearing` opens Watch Detail. With no wear today, `profile-log-wear` opens Log Wear, or Add Watch when the collection is empty. Other profiles use `collector-wearing` and `collector-no-wear`.
- Collection value: `profile-stat-value`, captioned `Collection value`, with a lock when `profile-edit-show-value` is off.
- `profile-edit` opens `profile-edit-popup`. It rejects a taken handle with `profile-edit-handle-error`. `profile-edit-photo` opens the system photo picker and `profile-edit-photo-remove` clears the picture.
- Tabs: `profile-tab-collection` (`profile-watch` opens Watch Detail), `profile-tab-wishlist` (`profile-wishlist-watch` opens Wishlist detail), and `profile-tab-posts` (`collector-post`, `profile-post-menu`).
- Settings, Plan: `profile-membership-copy` (`Free plan · up to 10 watches`, `Monthly plan`, `Annual plan`, or `Annual plan rescue`), `profile-upgrade`, `profile-restore`.
- Settings, Account: `profile-public`, `profile-stat-friends` (`X/3`), `profile-blocked-users`.
- Settings, Sign in and Preferences: `profile-continue-apple`, `profile-continue-google`, `profile-appearance`, `profile-haptics`, a plain Currency row, and `profile-font-licenses`, which opens the OFL notices.
- Settings, Delete Account: two alerts, then local state is wiped and the onboarding hook returns.
- Settings, Tester controls: feed lock, tier switcher, `tester-feed-activity`, `tester-add-follower`, `tester-load-demo`, `tester-reset-onboarding`.

## How to get to it (user POV)

Tap the "Profile" tab (person icon).

## Driving it with XCUITest

```swift
app.buttons["tab-profile"].tap()
XCTAssertTrue(app.descendants(matching: .any)["tab-header-profile"].waitForExistence(timeout: 5))
app.buttons["profile-edit"].tap()
XCTAssertTrue(app.staticTexts["Edit Profile"].waitForExistence(timeout: 5))
app.buttons["profile-save"].tap()
app.buttons["profile-settings"].tap()
XCTAssertTrue(app.staticTexts["Free plan · up to 10 watches"].waitForExistence(timeout: 5))
app.buttons["profile-delete-account"].tap() // scroll to it first
app.alerts.buttons["Continue"].tap()
app.alerts.buttons["Delete Account"].tap()
XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
```

Covered by `testProfileStatsEditAndDeleteAccount`, `testPublicProfileFromProfileTab`, `testEditAndDeleteOwnPost`, and `testFollowCollectorAndSeeFollowLists`. `testPrimaryPaywallDismissShowsRescueThenContinueFree` opens the paywall from `profile-upgrade`. `testCaptureTenCoreScreens` walks the 10 MVP screens for visual proof.

## Gotchas

- A fresh local profile name is "Collector" and the handle is `@collector`.
- Tester controls sit at the bottom of Settings, which hides the tab bar. Go back before you change tabs. Swipe up before tapping `tester-feed-3`. Do not look for a parent `profile-tester` identifier.
- Delete Account needs both confirmation alerts. The first uses Continue; the second uses Delete Account.
- Edit Profile is on the Profile tab as `profile-edit`, not in Settings.
