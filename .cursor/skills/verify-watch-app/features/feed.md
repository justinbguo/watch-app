# Feed

## Sub-features

- Invite gate (locked): Feed opens on the real collector preview. The first three posts scroll freely. The Feed then stops at a fixed-height blurred teaser with `feed-gate-invite`. The Collector Pass Tray opens 48 pt before that end and shows "Unlock the Feed", "Invite 3 collector friends to join TimeBox.", a pyramid of Friend 2 / Friend 1 / Friend 3 slots, the persisted invite code with a Copy pill, Share invite, Redeem a friend's code, and `feed-invite-close`.
- Unlocked feed: seeded collector wrist shots with author, handle, artwork, 0.0–10.0 rating, caption, like toggle, and a `...` menu.
- Comments: tap a post for its thread, or the comment icon to start typing. Replies nest one level. `@` suggests collectors. A locked Feed shows `post-detail-unlock` instead of the composer.
- Profiles: avatars, names, and `@username` links open `CollectorProfileView`.
- Notifications: `feed-notifications` lists likes, comments, replies, and mentions; a row opens the comment.
- Compose: pick a collection watch or attach a photo, set a rating, write a caption, Publish. `feed-compose-publish` sits in a bottom inset that stays above the keyboard.
- Moderation: Report works on posts, comments, and profiles and records a reason in the local store. Block User hides that collector's posts, comments, and notifications.
- Messages: `feed-messages` opens the inbox from locked or unlocked Feed. Inbox rows show collector, preview, and unread dot. `feed-message-@maya.wrist` opens Maya Chen's collector thread (`message-thread`) with no watch context card. `message-composer-send` appends the outgoing bubble. Tap a bubble to react.

The feed unlocks when `profile.feedUnlockedAt` is set or three invites are accepted (`AppState.isFeedUnlocked`). Profile tester controls can set `0/3`, `2/3`, or `3/3`. To test the unlock itself, tap `tester-simulate-friend` in the tray three times (Debug builds).

## How to get to it (user POV)

Tap the "Feed" tab (stack icon). A new user sees collector preview posts, then the invite overlay after scrolling past the third post.

## Driving it with XCUITest

```swift
app.buttons["tab-feed"].tap()
XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
app.swipeUp()
XCTAssertTrue(app.staticTexts["Unlock the Feed"].waitForExistence(timeout: 5))
app.buttons["tab-profile"].tap()
app.buttons["tester-feed-3"].tap()
app.buttons["tab-feed"].tap()
app.buttons["feed-compose"].tap()
```

Covered by `testFeedShowsInviteGateWithNoFriendsJoined`, `testMessagesInboxAndSendFromFeedPost`, `testFeedUnlockComposeReportAndBlock`, `testFeedEmptyWhenAllAuthorsBlockedOffersBlockedUsers`, `testLockedFeedStopsAtTheWallAndUnlocksFromTheTray`, `testCommentReplyMentionAndCollectorProfile`, `testNotificationsBellOpensTheComment`, and `testNotificationsListLikesCommentsAndReplies`.

## Gotchas

- A fresh store has zero accepted invites and no `feedUnlockedAt`, so Feed stays gated after the three-post preview. Unlock tests use Profile tester controls. Do not weaken the gate test to get past it.
- The same unlock rule lives in SQL as `public.feed_is_unlocked`. Changes to one side need a matching change to the other.
- Ratings display as tenths (`8.4`). Postgres still stores `feed_posts.rating` as a 1...10 smallint; `rating_tenths` is client-only.
- After Block User, that author's posts leave the feed immediately. Unblock lives on Profile → Blocked Users.
- If every author is blocked, Feed shows "Your feed is quiet" and `feed-manage-blocked`. Do not treat that as a blank screen.
