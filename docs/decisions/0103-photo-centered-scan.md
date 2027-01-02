# 0103 — Photo-centered scan and adjustable imports

Date: 2027-01-01

## Decision

Keep the collector's actual photograph central from capture through identification. Replace the catalog reel, artificial progress phases and minimum wait with a photo-centered inspection page that leaves as soon as identification answers. The page says `Reading your watch` while the paired-photo request is in flight. It does not invent intermediate observations or a percentage. A success haptic accompanies an actual identification. Reduce Motion uses a crossfade instead of matched photo movement.

The camera keeps its full-screen dark HUD. White framing corners settle inward slightly when on-device saliency finds a centered subject of sufficient size. A 32% black even-odd mask dims only the area outside the frame. Positioning advice is limited to what saliency measures: move closer, center the watch, or hold steady. Three consistent samples debounce guidance; one framing haptic per capture side avoids repeated buzzing. This is framing help, not watch recognition or a sharpness guarantee.

Front and caseback remain required. After the front, its thumbnail and `Front captured` appear above the second frame. `Now, the caseback` explains that its markings help identify the reference. Retaking the front clears both photos; canceling a caseback library adjustment preserves the front.

Library photos open `ScanPhotoAdjustmentView` before quality checks or upload. Collectors can pinch or use a slider to zoom, drag to reposition, rotate in 90-degree increments, reset, cancel, or use the crop. Preview and export use the same bounded crop geometry. Image orientation is normalized before adjustment. The chosen crop bypasses automatic subject cropping but still goes through OCR, glare/blur checks, upload limits and metadata stripping. No dependency or vendor is added.

The pending-image result retains the captured photo, with shared geometry from inspection. Generated or exact bundled artwork takes over when ready. The image gate from decision 0102 remains: neither pricing nor saving can advance before the image is ready; failure offers retry. Pricing remains explicit and paid, per 0097.

Identification distinguishes `Model identified · Reference unconfirmed`, `Reference recorded · <reference>`, and `Watch described · Not in the catalog`. A recorded reference can be caseback-corroborated or user-entered; this wording does not claim authentication. `Why this match` includes the front and caseback evidence, with magnification, beside the returned rationale. The photo viewer presents from the scan root so it uses the full screen rather than the thumbnail row’s bounds. Guessed references remain hidden.

## Files and events

`ScanPhotoCrop` owns crop geometry and export. `ScanCapturedPhoto` owns the shared photo presentation. `ScanEvidencePhotos` provides original-photo inspection. `ScanEvidenceCopy` owns certainty wording. `WatchPhotoPreparer` accepts `preservesCrop`; thin server/service boundaries are unchanged.

Events: `scan_framing_ready`, `scan_photo_adjustment_opened`, `scan_photo_adjusted`, `scan_photo_adjustment_cancelled`, and `scan_evidence_photo_opened`. Existing capture, caseback, correction and image-readiness events remain.

## Verification

Unit coverage checks crop bounds, preview/export correspondence, rotation, preserving the chosen crop, framing geometry and certainty copy. `testScanLibraryAdjustmentAndPhotoEvidence` covers crop controls, cancellation preserving the front, photo-centered inspection and both evidence photos in Light and Dark. Existing scan journeys cover large Dynamic Type, required caseback/retakes, quality warnings, uncertainty, reference correction, image gating, explicit pricing and saving. `SCREENS` maps the new views to these journeys.

Simulator fixtures can verify layout and state transitions but cannot establish live-camera saliency quality. Real-device framing and hand motion remain a hardware check.

### Completed local checks

On iPhone 17 Pro Simulator, the unit suite completed 354 tests with two existing skips and no failures (`20270101-215747`). All 23 affected Add Watch journeys passed across the scoped runs (`215630` for pending/caseback/retake, `215950` for 14 regressions, `221209` for six remaining journeys, and `221343` for the final crop/evidence flow). The pinned editor header passed the largest-text check in `221805`; its explicit-white camera close icon passed the final check in `222154`. Result bundles and screenshots live under `/tmp/watch-app-verify/` with those run IDs prefixed by `20270101-`.

Light/Dark screenshot review covered the outside-frame shade, editor, front thumbnail, inspection, certainty evidence and full-screen photo magnification. It caught and resolved a thumbnail-constrained photo viewer, off-center zoom and a split large-text editor title. The generated Xcode project includes all new files, and `git diff --check` passes. Live framing quality and haptics still need a physical-device check.
