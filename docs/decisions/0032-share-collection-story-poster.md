# 0032. Share Collection Story Poster

Date: 2026-12-23

## Status

Accepted

## Context

The previous Share your collection pop-up stretched a compact card with a flat fill, small loosely spaced watches, and a large empty gap above the total. Collectors asked for the Option 3 Story Poster: a framed 9:16 card floating on pure black, with studio lighting, a dramatic hero cluster, and tight editorial rows.

## Decision

- Present Share Collection as a `CustomPopupOverlay` full-bleed canvas on `#000000`, with a bare close `×` on the black stage.
- Float a 9:16 `SharePosterCard` with a 16 pt inset, 24 pt continuous corners, and a 1 pt inner specular rim.
- Light every colorway with a radial studio spotlight behind the watches and a vertical studio gradient. Obsidian Black is the default; Emerald, Espresso, Navy, and Ivory stay selectable.
- Scale the hero cluster to about 202 pt for three watches, overlap flanking watches at 0.88×, and keep hairline rules around a tight watch list and total.
- Keep Hide values, add Edit for up to six watches, five circular swatches, and a white Share CTA. Export the same poster through `CollectionShareRenderer`.

## Consequences

Share Collection reads as a luxury story card instead of a compact in-app sheet. Existing identifiers `collection-share-popup`, `collection-share-card`, `collection-share-privacy`, `collection-share-action`, `collection-share-close`, and `collection-share-value` stay in place.
