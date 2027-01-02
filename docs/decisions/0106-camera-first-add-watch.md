# 0106 — Camera-first Add Watch

Date: 2027-01-02

The source chooser devoted its largest surface to a decorative catalog watch and added a tap before capture. The collector selected the camera-first mockup, then refined the control layout: a centered shutter above a row of Link, Photos, Search and Add by hand.

## Decision

- Start `AddWatchFlow` at `.camera` using the full-screen custom overlay. Remove the source-menu stage, its watch hero and unused layout constants.
- Use the actual camera viewfinder rather than shipping the illustrative Cartier image from the mockup.
- Center the reticle on the full-screen viewport, independently of header, instructions and bottom controls. Camera crop and saliency geometry continue to use its actual screen frame.
- Tap the reticle to toggle square corners and a circle. Match the dimmed cutout to the chosen shape, keep the same bounds and center, and retain the choice through front/caseback and source navigation for this Add Watch session. Photos remain rectangular so the case and lugs are not discarded. VoiceOver announces Square/Circle and the switch action. Emit `scan_frame_changed` with shape/side; provide a selection haptic and a shared morph spring.
- Keep the 72 pt shutter centered above four equal-width actions with bare 24 pt symbols and wrapping Inter captions. Preserve 44 pt minimum touch targets.
- Link opens the existing link-import tray; Photos opens the system picker and crop editor; Search opens the existing catalog; Add by hand opens manual entry directly (decision 0107). Link/Search back navigation returns to capture.
- Keep front and caseback mandatory for photo scans. Caseback offers Photos and Retake front beneath its shutter, with the captured front still visible above. Do not carry the front-only source-switch actions into a partial scan.
- Camera denial disables shutter/flash and shows guidance without covering the alternative actions. Accessibility text uses two source columns to avoid splitting words and can scroll the guidance while the bottom controls remain available.
- Record `add_watch_source_selected` for camera, gallery, URL, search and manual routes. Capture records camera selection on the front shutter, rather than mere camera presentation.
- Preserve photo adjustment, image-readiness gating, explicit paid lookup, local persistence and all backend boundaries.

This supersedes the source-tray entry in decision 0105. Its link import, server catalog, scan questions and pricing integration remain in place.

## Verification

Unit coverage checks the initial full-screen camera and tray/card routes. UI coverage checks the reticle center against the full screen for front/caseback and normal/accessibility sizes, control geometry/order, source navigation, manual entry, library adjustment, link import, paired capture, denied-camera alternatives and accessibility text. Existing scan/save and free-cap journeys remain applicable. The final run passed 376 unit tests (2 expected skips) and 14 UI journeys; additional focused and smaller-phone runs cover the remaining affected paths. See `docs/audits/2027-01-02-camera-first-add-watch.md` for evidence and the build 6 device installation.

The frame transition interpolates one corner path into a circle: corner radii grow while the side gaps close, with the outside shade using the same radius. Both use `AppTheme.Motion.morph` (0.38 response / 0.90 damping) and can reverse mid-transition. Reduce Motion switches shapes without geometric animation. `WatchInFrameTests` checks intermediate bounds and mask geometry.
