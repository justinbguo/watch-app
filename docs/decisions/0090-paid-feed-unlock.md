# 0090: Paid plans unlock the Feed

Date: 2026-12-31
Status: Accepted

## Context

The approved business model lets Monthly, Annual, and Lifetime collectors use the Feed without inviting three friends. A lapsed plan should restore the invite gate unless those friends already joined.

## Decision

- `public.feed_is_unlocked` is true when `feed_unlocked_at` is set, three invites are accepted, or the collector currently has paid access.
- The paid check reads `entitlements` in the invoker function so Feed RLS can run as the signed-in collector.
- `AppState.isFeedUnlocked` and `LocalStore.isFeedUnlocked` use the same rule through `entitlementState.grantsPaidAccess`.
- A paid unlock does not stamp `feedUnlockedAt`. After a lapse, the Feed locks again unless three friends already joined.
- Paid profiles show a quiet `Pro` label beside the handle. `get_collector_profile` returns `is_paid` for that badge.

## Consequences

- Wear posts can still publish while the Feed is locked.
- Seeded preview collectors stay unmarked. The local client shows the badge from the signed-in collector's own plan until it loads real profiles.
