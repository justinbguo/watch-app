# Scan experience — native review

The six-screen direction was approved before implementation. Decision 0108 records the flow, story sources, cancellation and pricing boundaries.

## Native captures

- [Light](../design-explorations/scan-atelier/native-light.jpg)
- [Dark](../design-explorations/scan-atelier/native-dark.jpg)
- [Accessibility XXXL](../design-explorations/scan-atelier/native-large-text.jpg)

These are Simulator captures of the SwiftUI app, not the original composed mockups. The Debug fixture supplies synthetic watch photos and deterministic amounts. The Datejust reveal exercises the client story fallback because that fixture has no server fact. Separate server tests cover the fact returned by the existing reader call.

## Findings and corrections

- **P1, corrected:** translucent studio lighting let the underlying Collection show through. The lighting now has an opaque adaptive canvas beneath it.
- **P1, corrected:** About this watch approached the pinned Continue action. A more compact paid-result watch and tighter identity spacing preserve at least 8 pt clearance on iPhone 16e; the six-screen journey asserts it.
- **P1, corrected and visually verified:** at accessibility XXXL, the two-column Box/Papers controls split their words. They now stack, matching the condition options. The final accessibility journey selects both extras and verifies the stacked geometry.
- **P1, corrected and visually verified:** scrolled artwork could enter the status-bar region. The scan ScrollViews now use the existing top mask pattern.

## Critique

The real photo pair, complete identified watch, inline model story, and compact evidence give the flow a collector-specific identity. The watch leads identification/search; the amount leads the resolved price; Save appears on ownership. One primary action anchors each actionable page. Inter retains the maker/model hierarchy; the collection total alone uses Instrument Serif, with compact numeric evidence in mono. Both appearances retain the existing Gallery palette, neutral utility controls and flat emerald primary actions.

The pending route contains no invented amounts, completion percentages or listing counts. No estimate, failed artwork, paid access, cancellation and unpriced saving are separate states. Existing controls retain their press feedback and hit targets. Spatial continuity and the decorative optical pass respect Reduce Motion; continuous decoration also stops outside the active scene. UI-test captures suppress continuous animation, so stills verify layout rather than the temporal feel of motion.

## Verification evidence

- `deno check */index.ts _shared` passed.
- Shared Edge Function tests: **178 passed**; scan-lab tests: **48 passed**.
- `/tmp/watch-app-verify/20270102-003153`: **378 unit/schema tests**, 2 expected skips, no failures.
- `/tmp/watch-app-verify/20270102-003500`: **12 affected UI journeys passed** on iPhone 17 Pro. Covers the full scan/save, pending/cancel/retry, no estimate, unlisted identity, image readiness/failure, paid/free, evidence and matched ownership paths.
- `/tmp/watch-app-verify/20270102-004735`: the one-time Free collection-value reveal and subsequent lock/paywall passed.
- `/tmp/watch-app-verify/20270102-005231`: the full flow in both appearances and accessibility XXXL passed on iPhone 16e, including the final price-row clearance assertion.
- `/tmp/watch-app-verify/20270102-005516`: final accessibility XXXL journey passed on iPhone 16e. Reviewed the stacked selected extras, complete price range, scaled saved total and clean status-bar boundary.
- `/tmp/watch-app-verify/20270102-005613`: shared onboarding journey passed; inspected its sample price reveal.

No open P0/P1 visual findings remain in the reviewed scope. Accessibility captures intentionally include scrolling: long text and full amounts remain available above the pinned actions, with whole-word controls and an opaque status-bar boundary.

No production deployment or data change was performed. The same-call server story change is implemented and locally tested; it has not been deployed by this task.
