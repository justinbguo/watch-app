# 0024. Feed preview before the invite gate

Date: 2026-12-22

## Status

Accepted

## Context

Locked Feed used to replace the collector timeline with a full-screen invite card. On a physical iPhone that hid the reason to invite friends: wrist shots, ratings, and notes from other collectors.

## Decision

- Seed sample collector posts even while `inviteGate` is locked. Compose stays locked until three friends join.
- Show the real Feed immediately. The collector can scroll the first three posts (`FeedPreviewGate.previewPostLimit`).
- Below the third post, render a blurred teaser of the remaining posts and a scroll sentinel. When that sentinel appears, present a compact `CustomPopupOverlay` invite card.
- The pop-up keeps the existing unlock actions: progress, invite code, Share invite, Copy Invite Code, and Redeem a Friend's Code. Close or tap-outside returns to the preview. Scrolling past the third post again reopens the pop-up.
- Unlocking (`friendsJoined >= 3` or a redeemed path that sets `feed_unlocked_at`) restores free scrolling with no gate.

## Consequences

- `WatchAppTests` grows to 132 with preview-limit and unlock-state coverage.
- UI journeys open locked Feed on Maya Chen's post, then scroll to reveal the invite pop-up.
- Sample posts on a locked Feed are a preview, not an unlock. Posting still requires `feedLocked` to clear.
