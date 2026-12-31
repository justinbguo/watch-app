# 0084: One collection-value reveal, then locked prices

Date: 2026-12-31
Status: Accepted

## Context

The approved business model lets a free collector see what the collection is worth once, then asks them to subscribe before prices stay visible.

## Decision

- After the first owned watch, Collection shows the total once, records `user_settings.collection_value_revealed_at` through `reveal_collection_value()`, and opens the paywall.
- The timestamp is server-owned. A client cannot clear it.
- After that reveal, a free collector sees per-watch values, charts, gain/loss, Wishlist prices, Profile value, share totals, and their own Leaderboard value blurred behind an Unlock button that opens the paywall.
- Paid Monthly, Annual, and Lifetime keep prices visible.
- Other collectors' public Leaderboard values stay visible. Collector profiles still never show prices.

## Consequences

- Demo sample watches do not trigger the reveal.
- Reinstalling pulls the server timestamp when CloudSync is on, so the reveal does not repeat.
