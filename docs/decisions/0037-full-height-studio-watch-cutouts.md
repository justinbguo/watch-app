# 0037. Full-height studio watch cutouts

Date: 2026-12-23

## Status

Accepted

## Context

Portrait-square studio tiles left noticeable empty bands above and below each watch. The bundled `watch-<slug>` PNGs were 768×768 canvases whose opaque silhouettes filled only about 86% of the image height, with 54 px of transparent padding on the top and bottom. `StudioWatchTile` then added 8 pt of uniform inner padding. On a 2-column tile that is taller than it is wide, a square cutout fitted to width, so the watch occupied well under the tile height.

## Decision

- Trim every bundled transparent watch PNG to its non-transparent bounding box and keep a 10 px safety margin so lugs, crowns, and bracelet links stay intact. After the trim, each watch occupies about 97% of its own image height.
- Drop studio-tile vertical padding from 8 pt to 3 pt. Keep 8 pt horizontal padding so wide cases stay off the tile edge and the top-right bare heart.
- Keep `.scaledToFit()` and let studio artwork fill the available stage (`maxWidth` / `maxHeight` infinity) with no extra scale cap.
- Preserve the portrait-square ~1:1.08 tile, Editorial Floating Caption, single-line Inter Regular `Brand Model` truncation, JetBrains Mono price, and 10 pt heart padding.

## Consequences

- Collection 2-column, Collection 3-column, and Wishlist 2-column cards show the watch as the subject of the tile, filling about 94–96% of the 2-column tile height.
- List rows, catalog drills, detail heroes, onboarding, paywall, and Share also pick up the tighter cutouts because they share the same `watch-<slug>` assets.
- `StudioWatchTileProportionTests` lock the 3 pt vertical padding and 0.94–0.96 fill ratio. `WatchArtworkAssetTests` checks that every bundled cutout fills at least 94% of its image height.
- `WatchAppTests` grows from 176 to 178.
