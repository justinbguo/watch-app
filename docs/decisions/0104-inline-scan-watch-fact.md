# 0104 — Show the watch fact beneath the scan title

Date: 2027-01-01

Status: Accepted

The identification result hid its available watch-history fact behind About this watch. Show that existing fact immediately beneath the unified maker/model title so the result includes a little context while the image finishes.

Use centered 16 pt Inter Regular, secondary ink, 3 pt line spacing and an 8 pt gap beneath the title. Let the complete text wrap and scale with Dynamic Type. Do not add a Fun fact heading, icon, card or placeholder. Trim surrounding whitespace and omit blank facts. Decision 0108 extends the content source with a bounded fact from the existing identification request and exact-model curated client fallback; decision 0109 subsequently adds shared caching and one bounded text fallback for missing facts.

Remove the duplicate About this watch disclosure from identification. Keep it on the compact paid pricing result, where the estimate leads. The artwork readiness gate and explicit paid pricing flow remain unchanged. Existing scan presentation and detail-open events continue to cover this content.

Verification: the normal scan/save journey checks immediate fact visibility below the title in both appearances and still covers the paid history tray. The unlisted journey checks omission when no fact is returned. The large-text scan journey verifies wrapping and access to the pinned action. Run WatchAppTests with these affected UI journeys and inspect their screenshots.

Verified in `/tmp/watch-app-verify/20270101-221211`: 354 unit tests (2 expected skips), all 3 selected UI journeys passed. Reviewed the normal Light/Dark identification screenshots and the accessibility XXXL result; the fact wraps beneath the name and the primary action stays pinned.
