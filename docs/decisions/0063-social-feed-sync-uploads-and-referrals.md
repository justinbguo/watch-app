# 0063: Social Feed sync, wrist-shot uploads, and server-verified referrals

## Context

PR #72 landed Feed tables, `get_feed`, `redeem_invite_code`, and `create-upload-url`. The iOS client still kept posts, likes, comments, report/block, invite progress, and wrist shots on device. TB-16 asks for real Social Feed posts, validated Storage uploads, and a 3-friend unlock the server can prove.

## Decision

`LocalWatchAppService` stays the store the UI reads. When Supabase is configured, `FeedSync` copies Feed rows in the background. `-UITestMode` and an unconfigured app stay local-only, including the existing redeem-three-codes unlock used by UI journeys.

1. **Optimistic local writes.** Compose, like, comment, report, block, and redeem land in `LocalStore` first. `FeedSync` pushes the pending rows, then pulls `get_invite_gate`, `get_feed`, and `get_feed_comments`.
2. **Server unlock.** `get_invite_gate` returns the server invite code, accepted friend count, and `feed_unlocked_at`. Redeeming a friend's code records the invitee on that friend's gate. This collector unlocks only after three friends redeem this collector's code.
3. **Locked preview.** `get_feed` still returns three preview posts while locked. `0004_feed_sync_invite_gate.sql` lets a locked collector read comments on those preview posts. The Collector Pass Tray UX is unchanged.
4. **Wrist shots.** The client accepts JPEG, PNG, HEIC, and WebP, resizes the long edge to 1600 px, and re-encodes JPEG. Upload goes through `create-upload-url` into `feed-photos`. Remote objects download into the local photo cache so `WristShotArtworkView` keeps reading `photoData`.
5. **Moderation.** Reports insert into `content_reports`. Blocks insert into `user_blocks` and hide immediately through the existing local filters.

Wear-log history syncs through `CloudSync`; see `docs/decisions/0088-wear-log-cloud-sync.md`. A locked wear post still uploads through `log_wear` and `post_wear_to_feed` after the matching watch has synced.

## Consequences

- Without `SUPABASE_URL` and `SUPABASE_ANON_KEY`, Feed behavior matches the previous local build.
- Debug `Test: simulate a friend joining` still fills the tray locally. The next server pull restores the verified gate.
- Follows to seeded preview collectors stay local. Follows to real collector ids sync so the Following section can load.
