# 0035. Portrait-square watch card tiles

Date: 2026-12-23

## Status

Accepted

## Context

Two-column Collection and Wishlist cards used a short ~140 pt studio tile and a 112 pt watch cutout. Dials, bezels, and bracelets were hard to read at a glance.

## Decision

- Make 2-column studio tiles a portrait-square hero, about `1:1.08` and ~190 pt tall on a 393 pt phone.
- Keep 8 pt inner padding and fill about 88% of the tile with the transparent watch PNG.
- Pin the bare heart top-right with 10 pt padding. Keep Editorial Floating Caption below: unbolded Inter Regular single-line title with tail truncation and a 13–14 pt JetBrains Mono price.
- Give 3-column Collection cards a square studio tile with a generously filled cutout.
- Scale list and catalog thumbnails up (`84` pt rows, `148` / `156` pt catalog line art) so watches do not look lost in padding.

## Consequences

- `StudioWatchTile` sizes from aspect ratio instead of a short fixed height. `WatchArtworkView` gains a `.studio` presentation that fills the stage.
- `StudioWatchTileProportionTests` lock the portrait-square aspect, padding, fill ratio, and scaled thumbnails.
- `WatchAppTests` grows from 172 to 175.
- Later grid work must keep the taller 2-column tile and the Editorial Floating Caption. Studio-tile fill later rises to ~94–96% of tile height; see `0037-full-height-studio-watch-cutouts.md`.
