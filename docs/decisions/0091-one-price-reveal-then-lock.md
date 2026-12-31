# 0091: One collection-value reveal, then locked prices

Date: 2026-12-31
Status: Accepted

## Context

The approved business model lets a free collector see what the collection is worth once, then asks them to subscribe before prices stay visible.

## Decision

- After the first owned watch, the saved-watch page shows the unblurred collection total. `See my collection` then opens the paywall once. Closing that paywall records `user_settings.collection_value_revealed_at` through `reveal_collection_value()`.
- The timestamp is server-owned. A client cannot clear it.
- After that reveal, a free collector sees Collection photos and names. Totals, gain/loss, row prices, Watch Detail market price, Wishlist prices, Profile value, and Leaderboard totals blur, with a quiet `lock.fill` and no Unlock pill. Charts stay visible. Tapping a blurred value or lock opens the paywall. A Collection row tap still opens the watch. VoiceOver reads `Locked, unlock with Pro`. Scrolling tab roots mask the status bar so content stays below the clock.
- Share Collection defaults Hide values on and locks that control for a free collector after the reveal.
- Paid Monthly, Annual, and Lifetime keep prices visible.
- Leaderboard ranks and handles stay visible. Collector profiles still never show prices.

## Consequences

- Demo sample watches do not trigger the reveal.
- Reinstalling pulls the server timestamp when CloudSync is on, so the reveal does not repeat.
