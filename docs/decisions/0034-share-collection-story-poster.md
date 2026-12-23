# 0034. Share Collection Story Poster lighting

Date: 2026-12-23

## Status

Accepted

## Context

Share Collection already opened as a full-screen studio with a 6-watch cap, backdrop picker, and hide-values editor. The live preview still stretched the selected backdrop edge to edge, used a weak wash, kept the three-watch cluster small, and left a large gap above the total. Collectors asked for Option 3: a framed 9:16 Story Poster on pure black with real studio depth.

## Decision

- Keep the outer share canvas pure matte black, with a bare close `×` on that canvas.
- Float the 9:16 poster with a 16 pt inset, 24 pt continuous corners, and a 1 pt inner rim.
- Light every backdrop with a radial studio spotlight behind the watch cluster and a vertical studio gradient. Black stays the default.
- Scale the three-watch hero to a ~202 pt center watch with flanking watches tucked behind at 0.88×, and keep hairline rules around a tight spec list and total.
- Keep Hide values, Edit, the five existing backdrop identifiers, and the white Share CTA.

## Consequences

Share Collection reads as a luxury story card. Existing identifiers `collection-share-popup`, `collection-share-card`, `collection-share-privacy`, `collection-share-edit`, `collection-share-editor`, `collection-share-action`, `collection-share-close`, and `collection-share-value` stay in place.
