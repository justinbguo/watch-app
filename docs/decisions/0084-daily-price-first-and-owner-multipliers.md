# 0084: Daily prices come first, and owner condition adjusts the saved value

Status: proposed December 31, 2026. Adds to 0064 and 0066. Not deployed.

## Decision

- `watch_price_daily` is the tier-1 scan price even when eBay is enabled. Online listings fill in only when the daily cache has no value.
- Shared online lookups for a typed or known reference key by `price_group_id` when that group exists, so sibling versions within 10% share one search.
- Stale TTL is 7 days for high liquidity, 14 for medium, and 30 for low.
- `Estimate` may include `sample_count`, `seller_count`, and `confidence`. The scan result says `based on N listings` when a count is present.
- Condition and box & papers multipliers apply only to the collector's saved watch value. The public daily curve stays condition-agnostic.
  - Unworn 1.08, Excellent 1.00, Good 0.92, Fair 0.82. Unknown text leaves the price unchanged.
  - Box 1.03, papers 1.04, both 1.08.
- A sure scan returns a one-line `rationale`, such as `matched on dial text and bezel`.
- The first price poll after the immediate check waits 0.5 s.

## Consequences

- A scan with a daily price no longer waits on eBay.
- A sure `identify-watch` answer includes that daily estimate, with `sample_count` and `confidence`, when `watch_price_daily` has a row. A `choose` answer still leaves the price until the person picks.
- Confirm Watch still does not repeat the estimate. The saved collection value can differ from the scan headline once condition is known.
