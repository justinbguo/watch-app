# 0038. Add Watch camera as Option 3 Minimalist Halide HUD

Date: 2026-12-23

## Status

Accepted. Mode rail and Simulator watch preview superseded by `0042-add-watch-camera-simplified.md`.

## Context

Add Watch opened camera-first inside a rounded full-card pop-up with a drag handle, a `Photograph the watch` title, a boxed viewfinder, Hairline Ghost Search / Browse buttons, and a shutter with a green inner ring. Collectors picked Option 3 Minimalist Halide HUD: a quiet full-bleed camera with almost no chrome.

## Decision

- Present the Add Watch camera stage with `CustomPopupOverlay` `fullScreen` chrome: edge-to-edge live preview behind the status bar and home indicator, no drag handle, and no title block.
- Keep Search, catalog Browse, identifying, result, and Confirm Watch on the existing full-card overlay so those flows stay unchanged.
- Draw a minimal top bar with a bare `×` and a bare flash toggle, a thin translucent rounded reticle, and the Inter Regular caption `Align watch dial`.
- Use a classic white shutter with a thin outer ring and a solid inner disc. Do not draw a green ring. Flank the shutter with the photo library thumbnail / icon and a bare Search glyph.
- Place a typographic mode rail under the shutter: `Camera` · `Search` · `Browse` · `Manual` in Inter Medium. Camera is active with a tiny dot. Search, Browse, and Manual open the existing flows.
- Keep the existing accessibility identifiers (`add-watch-camera-stage`, `add-watch-shutter`, `add-watch-open-search`, `add-watch-open-catalog`, `enter-manually`, `add-watch-close`) so UI journeys keep working.
- Device builds toggle the back-camera torch. Simulator builds keep the sample-watch preview; tapping the preview cycles samples.

## Consequences

- `WatchAppTests` grows from 178 to 180 with Halide chrome, caption, mode-rail, and source-scan coverage.
- `WatchAppUITests` stays at 23 journeys and now asserts `Align watch dial` on the camera stage.
- Later camera work should keep the full-bleed HUD and the white shutter. Do not restore the boxed viewfinder, green shutter ring, or `Photograph the watch` header.
