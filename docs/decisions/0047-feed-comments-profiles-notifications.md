# 0047. Feed comments, collector profiles, notifications, and a fixed gate

Date: 2026-12-24

## Status

Accepted. Supersedes the scroll trigger in 0025 and 0036. The Collector Pass Tray layout in 0036 stands.

## Context

Posts could be liked but not opened or discussed. Names and handles led nowhere. The invite tray opened from a 1 pt view's `onAppear` in a lazy stack, above a teaser that grew with the number of hidden posts. It opened at a different point each time.

## Decision

**Comments**

- `FeedComment` threads are one level deep. A reply to a reply joins the same thread and starts with an `@username`.
- Comments read oldest first. Two replies show; the rest sit behind `View N more replies`.
- A locked Feed is read-only, except on your own posts, because a wear can post while locked.
- Deleting your comment removes its replies. Blocking a collector hides their comments, the replies under them, and their notifications.

**Mentions**

- `@username` links only when the handle belongs to a known collector. Handles are unique, so Edit Profile rejects a taken one.

**Profiles**

- `CollectorProfileView` shows posts and watches, never prices or collection value.
- `SocialRouter` owns navigation and pop-ups for posts, comments, and collectors. Feed and Profile each hold one.
- A post the locked Feed hides stays locked from profiles and notifications.

**Notifications**

- A bell in the Feed header lists likes, comments, replies, and mentions. Opening it marks them read; new ones keep their dot for that visit.

**Gate**

- A locked Feed ends at a teaser of fixed height. It uses a plain `VStack`, because a lazy stack estimates its height.
- `FeedGateWall` opens the tray 48 pt from the end. After a dismissal it re-arms 120 pt back up, or opens again on a 32 pt pull past the end.
- When the third friend joins, the tray shows `Feed unlocked` for 1.2 s and closes.

**Testing**

- Debug builds add `Test: simulate a friend joining` to the tray. It uses the real invite path. Profile's `0/3 Locked` resets it.
- Profile's `Simulate likes and comments` creates activity, because no other users exist locally.

## Consequences

- Comments and notifications live in the local JSON store. `0001_initial_schema.sql` has no tables for them. Shared comments, live notifications, and push need a backend.
- Stores from older builds get the sample comments on first launch.
- Follows stay in `docs/later.md`.
