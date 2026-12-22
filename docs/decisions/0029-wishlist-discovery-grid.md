# 0029. Wishlist discovery grid

Date: 2026-12-22

## Status

Accepted

## Context

Wishlist opened on a barren empty state and asked collectors to walk a catalog pop-up before a watch landed on the list. Device feedback asked for a browseable page: many watches, tabs for recommended pieces and brands, and a tap to save.

## Decision

- Keep Wishlist alive on every visit. The header stays `Wishlist` with a saved count and bare search / `plus` icons. No circular wells.
- Default to `For you`: exactly 10 unique catalog watches. When onboarding stored a favorite brand, prioritize up to four watches from that brand, then fill with iconic collector pieces and remaining catalog refs. Map `Casio / G-Shock` onto catalog `Casio`.
- Add `Saved (N)` beside `For you` after the first save, plus `All` grouped by brand and one tab per catalog brand.
- Show a 2-column equal-height grid of transparent watch PNGs, Brand, Model, JetBrains Mono value, and a heart. One tap saves an unsaved watch. A saved card opens a compact `CustomPopupOverlay` for target price, Move to Collection, and Remove.
- Keep the custom-watch pop-up on the header `plus` for pieces outside the catalog.

## Consequences

- `WatchAppTests` grows with `WishlistDiscoveryTests` covering the 10-watch recommendation, favorite-brand priority, and brand-tab filtering.
- UI journeys save Grand Seiko Snowflake from the discovery grid instead of the old empty-state catalog walk.
- Rank remains a client-only field. Sample prices stay labeled until a licensed source exists.
