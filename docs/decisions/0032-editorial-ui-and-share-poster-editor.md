# 0032. Editorial UI polish and full-screen Share Collection editor

Date: 2026-12-23

## Status

Accepted

## Context

Collection, Wishlist, Feed, and Share still carried loud emerald pills, tall discovery cards, a chunky Message control, and a nested Share your collection pop-up. Collectors asked for quieter editorial cards, a 6-watch share cap that still scales, a TimeBox-branded full-screen poster, and a pre-share editor for backdrop, order, and featured watches.

## Decision

- Restyle Wishlist discovery / saved cards and Collection 2-column cards as Editorial Floating Caption: a borderless studio tile, transparent watch PNG, bare heart, single-line unbolded title with tail truncation, and a 14 pt mono price 4 pt below. Keep 3-column Collection cards compact and consistent. Tile height later grows to a portrait-square stage; see `0035-portrait-square-watch-card-tiles.md`.
- Keep `FloatingIconTabBar` neutral: charcoal/obsidian capsule, muted selected pill, no emerald fill or glow.
- Replace Collection timeframe and sort enamel pills with Editorial Rail underlines. Keep emerald Soft Enamel for `+ Add Watch` only. Slim Add Watch and Share to 45 pt. Move the view-mode toggle left of `Value` into a quiet hairline container and pin Search on the trailing edge. Restyle the Demo tag as a quiet charcoal pill.
- Replace Wishlist discovery tabs with Matte Chalk.
- Compact the Feed Message button to about 35 pt with a bare icon and no green tint.
- Replace the nested Share pop-up with a full-screen `CustomPopupOverlay` studio. The poster uses the TimeBox cube lockup, caps featured watches at `SharePosterConfig.maxWatches = 6`, adapts hero layout by count, and keeps editor chrome out of the exported image. Collectors can hide values, pick a studio backdrop, and reorder or select watches in a compact custom editor. The default backdrop is Black / Obsidian, followed by Deep Forest, Warm Charcoal, Midnight Navy, and Champagne Ivory. The Share CTA is white with black type.

## Consequences

- `WatchAppTests` grows from 160 to 164 with `SharePosterConfig` coverage for the 6-watch cap, reorder, selection limits, background theme, and hide-values. Inter typography coverage later brings the suite to 167; see `0033-inter-typography.md`.
- `WatchAppUITests` stays at 23. The share journey opens the full-screen studio, the watch editor, hide-values, and close.
- Later Collection work must keep Editorial Rail, the left view-mode toggle, and trailing Search. Share must stay a custom full-screen overlay, never a native `.fullScreenCover`.
