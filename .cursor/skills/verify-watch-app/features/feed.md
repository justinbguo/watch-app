# Feed

## Sub-features

- Invite gate (locked): "Invite 3 friends to unlock the feed", a progress label "N of 3 friends joined", a progress bar, and a "Share invite link" button. The button does nothing yet.
- Unlocked feed: empty state "No takes yet", or a list of posts with "Rating N/10" and a description.

The feed unlocks when `profile.feedUnlockedAt` is set or three invites are accepted (`AppState.isFeedUnlocked`).

## How to get to it (user POV)

Tap the "Feed" tab (stack icon). A new user sees the gate.

## Driving it with XCUITest

```swift
app.tabBars.buttons["Feed"].tap()
XCTAssertTrue(app.staticTexts["0 of 3 friends joined"].waitForExistence(timeout: 5))
XCTAssertTrue(app.staticTexts["Invite 3 friends to unlock the feed"].exists)
```

Covered by `testFeedShowsInviteGateWithNoFriendsJoined`.

## Gotchas

- The stub returns zero accepted invites and no `feedUnlockedAt`, so the unlocked state cannot be reached from the UI today. Testing it needs a stub change or a launch argument. Do not weaken the gate test to get past it.
- The same unlock rule lives in SQL as `public.feed_is_unlocked`. Changes to one side need a matching change to the other.
