# 0045. Log Wear replaces Add Watch on the Collection action row

Date: 2026-12-24

## Status

Accepted. Reverses the wear-log removal in 0020 and supersedes 0040: Brushed Steel is removed.

## Context

`Add Watch` held the widest button on Collection, but a collector adds a watch rarely and wears one daily. Pass 5A removed the wear-log UI and left the service and stored data in place.

## Decision

- `Log Wear` first took the Brushed Steel slot and looked washed out on the pale canvas. Five alternatives were mocked, and the collector chose the Today card: the last worn watch, `What are you wearing?`, and a flat emerald pill in one tappable card.
- `Share` becomes a bare icon right of the view switcher and keeps the `collection-share` identifier.
- `BrushedSteel` tokens, fill, style, and tests are deleted because nothing else used them.
- Add Watch becomes a bare `plus` left of the view switcher and keeps the `collection-add` identifier.
- `LogWearSheet` is a compact pop-up: pick a watch, add an optional description, and opt in to a Feed post.
- `Post to Feed` starts unchecked, so a wear stays private unless the collector chooses otherwise. It is disabled while the Feed is locked.
- A watch counts one wear per calendar day. A second log that day replaces the description.
- Wear posts have no rating. `FeedPostDraft.ratingTenths` is optional, and `FeedPostCard` hides an absent rating. An empty description posts as `On the wrist today.`
- The wear saves before the post, so a failed post never loses it.
- Watch Detail shows the count in a `Wears` row under `Condition`.
- Profile wear totals and the daily wear reminder stay removed.

## Consequences

- `WearLogEntry` gains an optional `note`. Older `store.json` files decode without it.
- Wears stay on the device. `0001_initial_schema.sql` has no `wear_logs` table, so a live backend needs a migration.
- Deleting a watch deletes its wears. Replacing the demo collection clears demo wears.
