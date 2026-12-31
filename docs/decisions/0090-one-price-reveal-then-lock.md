# 0090: One collection-value reveal, then locked prices

Date: 2026-12-31
Status: Accepted

## Context

The approved business model lets a free collector see what the collection is worth once, then asks them to subscribe before prices stay visible.

## Decision

- After the first owned watch, the saved-watch page shows the unblurred collection total. `See my collection` then opens the paywall once. Closing that paywall records `user_settings.collection_value_revealed_at` through `reveal_collection_value()`.
- The timestamp is server-owned. A client cannot clear it.
- After that reveal, a free collector sees Collection photos and names, and only the price, chart, gain/loss, Wishlist prices, Profile value, share totals, and every Leaderboard dollar total blurred behind an Unlock button that opens the paywall. A Collection row tap still opens the watch. Watch Detail locks the market price and chart together, with one Unlock capsule and cost basis left visible. Collection masks the status bar so scrolled blur stays below the clock.
- Share Collection defaults Hide values on and locks that control for a free collector after the reveal.
- Paid Monthly, Annual, and Lifetime keep prices visible.
- Leaderboard ranks and handles stay visible. Collector profiles still never show prices.

## Consequences

- Demo sample watches do not trigger the reveal.
- Reinstalling pulls the server timestamp when CloudSync is on, so the reveal does not repeat.
