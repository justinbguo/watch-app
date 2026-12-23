# 0034. Share Collection Story Poster lighting

Date: 2026-12-23

## Status

Accepted

## Context

Share Collection already opened as a full-screen studio with a 6-watch cap, backdrop picker, and hide-values editor. The live preview still stretched the selected backdrop edge to edge, used a weak wash, kept the three-watch cluster small, and left a large gap above the total. Collectors asked for Option 3: a framed 9:16 Story Poster on pure black with real studio depth.

## Decision

- Keep the outer share canvas pure matte black, with a bare close `×` on that canvas.
- Float the 9:16 poster with a 16 pt inset, 28 pt continuous corners, 22 pt inner padding, and a 1 pt inner rim.
- Lock the poster card width before laying out children, and fit the hero cluster inside that inner width so watch names and prices cannot clip.
- Light Obsidian Black with a graphite studio halo (`#242827`) fading into `#090A0A`. Other backdrops keep a radial spotlight and vertical studio gradient. Black stays the default.
- Scale the three-watch hero to fit the card, keep flanking watches tucked behind at 0.88×, and push the hairline-ruled spec list and total toward the lower portion of the card.
- Keep Hide values, Edit, the five existing backdrop identifiers, and the white Share CTA.

## Consequences

Share Collection reads as a luxury story card. Existing identifiers `collection-share-popup`, `collection-share-card`, `collection-share-privacy`, `collection-share-edit`, `collection-share-editor`, `collection-share-action`, `collection-share-close`, and `collection-share-value` stay in place.
