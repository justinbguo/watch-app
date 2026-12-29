# 0064: WatchCharts-lite market pricing

Date: 2026-12-28
Status: Accepted. The `market-pricing` function and its on-demand lookup were removed by 0066.

## Context

Collection value, Confirm Watch, and Wishlist targets still read placeholder catalog estimates. TB-21 asks for a WatchCharts-lite schema, a valuation engine, a provider-abstracted refresh path, and a read-only iOS client that falls back offline.

## Decision

- `watch_references` is the canonical market catalog. Thin dial or variant rows set `parent_reference_id` so low-volume comps roll up.
- `watch_price_comps` stores normalized sold and asking-removed observations. Clients cannot read or write this table.
- `watch_price_daily` caches a condition-agnostic curve: trimmed median, EMA-30 (`alpha = 0.06`), p25/p75, 30-day count, window, and confidence. Missing days carry the latest median forward.
- Low-volume windows widen from 30 days to 90 days, then the last 10 comps, then the parent reference.
- `market-pricing` refreshes by liquidity tier and looks up unseeded references on demand. The default provider is web-grounded search with a deterministic seed fallback. An eBay sold-comp provider can replace it without iOS changes.
- iOS reads the cache through `MarketPricingClient`. Confirm Watch, Collection P&L, 1M–ALL curves (from the watch add-date when older points are missing), and Wishlist target comparison use that cache, then local catalog estimates.

## Consequences

- Headline market value ignores condition and box/papers; those stay optional metadata on comps.
- `catalog_price_history` remains the sample series used when the market cache is empty.
- A licensed sold-comp feed is still required before treating the numbers as production-grade market data.
