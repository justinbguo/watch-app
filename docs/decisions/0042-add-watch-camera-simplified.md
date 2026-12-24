# 0042. Simplify the Add Watch camera

Date: 2026-12-24

## Status

Accepted. Supersedes the mode rail and Simulator watch preview in `0038-add-watch-halide-hud.md`.

## Context

The camera offered Search twice: a glyph beside the shutter and a mode-rail label. Browse and Manual crowded the shutter, and the Simulator drew a sample watch over the preview.

## Decision

- Remove the `Camera` · `Search` · `Browse` · `Manual` rail and the Add Watch catalog stage. Wishlist keeps `WatchCatalogBrowser`.
- Keep one Search glyph beside the shutter and raise it from 17 pt to 24 pt.
- Keep the camera's top-left `×` and top-right flash.
- On Search, replace the top-right `×` with a `plus` that opens the manual form (`enter-manually`). The back chevron returns to the camera.
- Draw no watch artwork over the preview. Simulator shows plain black, and its shutter identifies a sample Submariner.

## Consequences

- Leaving Add Watch from Search takes two taps: back, then `×`.
- Add Watch search lists 12 watches until the collector types. The rest of the catalog is reachable by query.
- UI journeys add watches through Search. Brand-catalog coverage moves to Wishlist. Test counts stay at 190 unit and 23 UI.
