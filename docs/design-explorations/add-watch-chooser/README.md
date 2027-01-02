# Add Watch chooser — design exploration

Four proposed entry points, rendered at 402 × 874 points, January 2, 2027. These images remain static design proposals, not simulator captures. The selected camera-first layout is implemented separately in decision 0106.

## Recommendation

Selected direction: **03 — Camera first**. The camera shutter is centered above a separate row of **Link, Photos, Search, Add by hand**, in that order. Secondary actions use matching bare icons and labels; Add by hand uses a pencil and opens manual entry.

**02 — Collector’s desk** remains an alternative. Original, brand-neutral front and caseback illustrations explain the two-photo requirement. Camera and photo-library actions remain prominent, with catalog and link actions available directly.

For the smallest and fastest recurring interaction, **01 — Quick add** is the strongest alternative. It keeps collectors in context and removes the decorative hero completely.

| Concept | Change | Tradeoff |
| --- | --- | --- |
| 01 — Quick add | Compact bottom tray; prominent camera action and three clearly labeled alternatives. No watch illustration. | Less expressive; most efficient option when adding repeatedly. |
| 02 — Collector’s desk | Full-page introduction with original front/back diagrams and clear capture expectations. | Uses a full page for a choice that could fit in a tray. |
| 03 — Camera first | Add opens the viewfinder immediately; the centered shutter sits above a row of Link, Photos, Search and Add by hand. | Saves a tap for scanning, but invokes camera access before a person chooses a source. Permission-denied state needs direct access to the alternatives. |
| 04 — Catalog first | Search at the top, compact source actions, then useful brand browsing. | Best for collectors who know the model; camera users take one additional tap compared with 03. |

## Assets and behavior

- Typography and colors use the current TimeBox Gallery design language.
- Concept 02's watch illustrations are new and drawn in `render.py`; they do not identify any real watch or reference.
- Concept 03's viewfinder is illustrative, composited from an existing Cartier cutout. In the product it would show the camera feed, not a promotional asset.
- Concept 04's watch thumbnails use existing catalog assets, where the images help select a brand rather than decorate the primary action.
- Photo flows still require front and caseback. Identification is not a promise of immediate valuation. Pricing and image-readiness gates remain part of the downstream flow.
- All four preserve access to camera, photo library, catalog search and link import. Concepts 03 and 04 also surface the existing manual-entry path.
- Generating these mockups does not change app source, dependencies, backend configuration or on-device data. See decision 0106 for the subsequent implementation.

## Files

- `comparison.jpg`: all four concepts together.
- `options-01-02.jpg` / `options-03-04.jpg`: readable paired comparisons.
- `01-quick-add.png` through `04-catalog-first.png`: full-resolution individual screens.
- `render.py`: reproducible proposal artwork using bundled fonts and existing Pillow.
- `implemented-square.png` / `implemented-circle.png`: final running-app screenshots using the simulator photo fixture. The physical device shows its live camera feed.

Rendered images were visually inspected for spacing, legibility and cropping. These are composition studies; implementation would still need Dynamic Type, VoiceOver, small-screen and appearance verification.
