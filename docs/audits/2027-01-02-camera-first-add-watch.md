# Camera-first Add Watch verification

Implemented decision 0106 and installed TimeBox **0.1.0 (6)** on guo phone in place. Device installation and launch succeeded. No local-store reset, dependency addition, schema change or backend deployment was performed for this work.

## Result

- Add Watch opens the live camera directly.
- The centered shutter sits above Link, Photos, Search and Add by hand.
- The framing guide is centered on the full screen, independently of the safe-area controls.
- Tapping the guide switches square/circle and retains the choice through source navigation and caseback capture.
- One animatable outline rounds its corners and closes its gaps into a circle. The shade interpolates the same circular corner geometry with the shared morph spring; Reduce Motion changes shape immediately.
- Accessibility text uses two source columns with whole words and scrollable instructions above the fixed-center guide.
- Existing front/caseback capture, photo adjustment, image readiness, paid pricing and Free-cap behavior remain covered. Manual-entry behavior is documented separately in decision 0107.

## Evidence

| Run | Result |
| --- | --- |
| `/tmp/watch-app-verify/20270102-002241` | Final iPhone 17 Pro run: 376 unit tests, 2 expected skips, 0 failures; 14 UI journeys, 0 failures. Includes the final outline/shade geometry, source toggling and persistence, scan recovery, paid pricing, catalog and tour. |
| `/tmp/watch-app-verify/20270102-001529` | iPhone 16e: both focused UI journeys passed, including centered square/circle capture and largest accessibility text. The initial mask test assertions in this run were corrected to inspect the rendered CoreGraphics path and passed in the final unit suite above. |
| `/tmp/watch-app-verify/20270102-000447` | Three focused iPhone 17 Pro UI journeys passed: sources/gallery, camera-denied alternatives and largest text. |
| `/tmp/watch-app-verify/20270102-000059` | Initial unit suite and six focused UI journeys passed, covering manual/search/link routes and gallery cancellation. |
| `/tmp/watch-app-verify/20270102-000306` | Twelve additional affected journeys completed successfully before the run was interrupted to prioritize the requested frame refinements. The remaining journeys were completed in the final run. |

The reticle assertions compare both axes against the full screen within 2 points, ensure the shutter stays below the frame, and check source order and minimum touch targets. Intermediate native path renders and unit tests verify unchanged bounds, a clear center, and a gradually changing mask. Screenshots were reviewed for light/dark appearance, source hierarchy, square/circle shading, whole-word accessibility labels and updated tour guidance. The recorder did not provide a usable live transition clip; motion verification uses the actual animatable source and rendered intermediate geometry, not a claimed screen recording.

Final simulator images are in `docs/design-explorations/add-watch-chooser/implemented-square.png` and `implemented-circle.png`. Their watch photograph is the test fixture; the physical-device preview is the live camera feed. Build evidence is `/tmp/timebox-camera-first/phone-build-final.log`.

`git diff --check` passed. The existing working-tree changes were preserved; no commit or production action was performed.
