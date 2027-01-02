# Collection

## Sub-features

- Onboarding welcome: a watch and its sample value on the green stage, "Every watch you own, in one place", and Sign in with Apple.
- Onboarding steps: see `docs/onboarding.md`. No step saves a watch, so Collection starts empty and the tour follows.
- Next-step card (`collection-setup`) under Log Wear after onboarding, until finished or dismissed. Demo collections never show it.
- Empty state: the full page with `$0`, `portfolio-chart-empty`, a disabled `collection-share`, and a `Start here` bubble that points at the `plus` (`collection-empty-add`). Collection has no title header.
- Log a wear: the `What are you wearing?` card (`collection-log-wear`) sits under the chart range pills and shows the last worn watch. The full-screen flow picks a watch (`log-wear-watch-<brand>`, then `log-wear-next`), takes an optional wrist shot (`log-wear-shutter`), then an optional description (`log-wear-note`), and can post to the Feed (`log-wear-post`), locked or not. `log-wear-save` closes it.
- Add a watch: the bare `plus` (`collection-add`) sits left of the view switcher. Add Watch opens a full-bleed Halide camera HUD (`add-watch-camera-stage`, `Center the dial`). Search (`add-watch-open-search`) stays one tap away, and its top-right `plus` (`enter-manually`) opens the manual form. Demo collections do not count toward the Free cap. If the collector already owns the plan cap (Free 10; Monthly and Annual have no limit), the paywall opens with that limit. The first owned watch replaces a demo collection.
- Share: `Share` (`collection-share`) sits right of the view switcher when the collection has at least one watch. It opens the full-screen `collection-share-popup` studio on pure black with a floating content-height `collection-share-card`, `collection-share-value`, `collection-share-privacy`, `collection-share-edit`, `collection-share-editor`, `collection-share-action`, and `collection-share-close`. Hide values removes `collection-share-value` from the poster while the Collection header total can stay on screen behind the studio. Empty collections hide the share action.
- Portfolio header: hero balance (`portfolio-value`) sits below the top safe area, optional quiet `Demo` pill (`collection-demo-pill`) on demo collections, a single delta line (`portfolio-gain-loss`) such as `+$1,050 (+10.7%) Past year`, a full-bleed chart with no axes, and Editorial Rail timeframes `1M`, `3M`, `6M`, `1Y`, `ALL`. Drag the chart to scrub; the hero shows that date and value, then returns to the live total on release. There is no collapsing pinned header.
- Sort: Editorial Rail tabs for Value, Gain/Loss, Recent, Brand sit in a horizontal strip. The `plus`, view-mode toggle, and Share icon sit at the trailing edge. The view-mode button cycles list, two-column, and three-column layouts.
- Watch rows: shared `WatchListRow` with 84×84 artwork, single-line Brand + Model, fixed mono reference, estimated value, and gain/loss. Rows use `watch-row-<brand>`. Grid cards use `watch-card-<brand>` on portrait-square 2-column tiles and square 3-column tiles, with the watch cutout filling nearly the full tile height. Tapping a row or card opens Watch Detail with a bare `watch-detail-back` chevron and no `Watch` title.
- Watch detail: single-line Brand + Model (`watch-detail-name`, for example `Rolex Submariner`), mono reference, estimated value and delta, maker logo, a full-width scrubbable chart (`watch-valuation-chart`, date `watch-chart-selection`), timeframes (`watch-range-1Y`), then detail rows for Box, Papers, and Reference match. Pencil (`watch-edit`) and trash (`watch-delete`) icons sit top-right. Wear log is gone.
- Add search: `add-watch-search`, results `add-watch-catalog-<id>`, `add-watch-search-back`, and `enter-manually`. Confirm Watch shows read-only Brand / Model / Reference after a match, then Purchase price, Condition, extras, origin, tags, and Notes. Identifying (`building-title`) shows the real front/caseback pair until the answer arrives, then the photo result shows its name (`scan-result-name`), artwork, facts, and `Find the price` (`scan-result-continue`). No value is shown until that explicit paid action. Free opens `scan_price`; its close keeps `Find the price` (`scan-result-continue`) and reveals `Save to collection` (`scan-result-save`) beneath it, with no rescue. Save opens ownership details; Find the price can reopen the paywall. Paid results add `scan-result-value` and `scan-result-range` before Confirm Watch. Both listed and unlisted watches use this flow.

## How to get to it (user POV)

Launch the app. Complete onboarding, launch with `-UITestDemoCollection`, or launch with `-UITestSkipOnboarding`. The Collection tab is selected by default.

## Driving it with XCUITest

```swift
app.launchArguments = ["-UITestMode", "-UITestDemoCollection"]
app.launch()
XCTAssertTrue(app.descendants(matching: .any)["portfolio-value"].waitForExistence(timeout: 5))
app.buttons["portfolio-range-ALL"].tap()
app.descendants(matching: .any)["watch-row-Rolex"].tap()
XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
app.buttons["watch-edit"].tap()
XCTAssertTrue(app.descendants(matching: .any)["edit-watch-popup"].waitForExistence(timeout: 5))
```

Covered by `testOnboardingHookQuestionsAhaPaywallAndCollection`, `testOnboardingFirstTimerTrialAndReminder`, `testTourLightsUpEachStopAndEndsOnCollection`, `testCollectionAddOpensHeaderlessBrandCatalog`, `testCameraFirstAddWatchSwitchesToSearchAndCatalog`, `testCollectionSwitchesToThreeColumnGrid`, `testShareCollectionPopupOpensAndDismisses`, `testWatchDetailAndEdit`, `testLogWearCountsOnWatchDetailAndPostsToFeed`, `testConfirmWatchKeepsMatchedIdentityReadOnly`, `testManualConfirmWatchKeepsIdentityEditable`, `testEmptyCollectionAndWishlistShowPrompts`, `testFreeCapOpensPaywallOnAddWatch`, `testPrimaryPaywallDismissOpensTheGiftAndXKeepsFree`, and `testRescuePaywallClaimRecordsDiscountedStandard`. The onboarding journey answers every step in the order `docs/onboarding.md` lists. After the primary paywall, tests tap `paywall-close` and then `rescue-close`.

## Gotchas

- Adding a watch emits `watch_added` through `EventLogger`. UI tests do not assert events.
- Empty Collection uses `collection-empty-add`. A filled Collection uses the bare `collection-add` icon and shows `collection-log-wear` and `collection-share`. `-UITestMode` resets Collection to list rows.
- After a trial starts, the reminder pop-up appears. Dismiss it with `notification-not-now`. Free collectors never see it.
- The primary paywall no longer has `paywall-continue-free` or `paywall-not-now`. Abandon with `paywall-close`, then leave the gift with `rescue-close`, except `scan_price`, which closes directly to saving.
- Demo Collection seeds three watches. Default sort is Recently Added, so Rolex may sit below the fold. Scroll before tapping `watch-row-Rolex`.
- Demo watches are sample data. `Add Watch` on a demo collection opens the camera. Free-cap journeys tap `add-watch-open-catalog` and add three owned watches through the catalog before expecting the paywall.
- A watch counts one wear per day. Logging it again the same day edits the description. There is no `wear_logs` table.
- `-UITestMode` skips the Soft Tuck splash overlay so journeys start on onboarding or the tab shell.

`testScanPricePaywallDismissalSavesWithoutValuation` and `testScanPricePurchaseContinuesToEstimate` cover the two price-paywall outcomes. An unpriced save shows `Your watch and its details are saved.`, stores no price ticket, and does not trigger the first-value reveal paywall.


Gallery verification: inspect the shared hierarchy across core tabs, watch detail, scan, confirmation, Saved and primary paywall in Light/Dark. Scan rationale is inside `scan-result-details`; history is inside `scan-result-history`. The contextual paywall exposes `paywall-scan-watch`. `testScanCasebackAtLargeText` checks the identity and paywall with accessibility text. Confirm the sticky action remains reachable, facts stack, models wrap and the watch remains whole. Also inspect the paywall on an available smaller iPhone. See decision 0098.

At accessibility sizes, scroll the empty Collection Add button clear of the tab bar before opening capture. The guide becomes a full-width wrapping button and timeframe rails scroll. `testScanCasebackAtLargeText` captures that entry state as well as the scan and contextual paywall.

At accessibility text sizes, paywall billing and legal links join the scroll content while the main action stays pinned. Legal links stack and wrap. Redundant Gallery eyebrows are removed at every text size (decision 0101); scan names retain close-button clearance. The large-text journey scrolls through plan selection and the complete legal footer.


Image completion gates photo-scan progression (decision 0102). While `scan-result-continue` reads Creating image…, it is disabled and neither pricing nor Confirm Watch may open. `scan-image-retry` handles failed generation/download or polling timeout; Close remains available. Successful downloads enable the existing action without starting pricing automatically.


Photo scan adjustment and evidence: `testScanLibraryAdjustmentAndPhotoEvidence` covers both appearances, imported-photo rotate/zoom/reset/use, cancellation on caseback while preserving the front, photo-centered identification and magnifiable source photos. Decision 0103 keeps paired capture, the 0102 image-readiness gate and the 0097 paid-price action.


Add Watch opens directly into the camera (decision 0106). The centered `add-watch-shutter` sits above Link (`add-watch-source-url`), Photos (`add-watch-library`), Search (`add-watch-open-search`), and Add by hand (`add-watch-manual`). Link and Search return to the camera. Photos/link images use the crop editor before required caseback; manual entry opens its guided identity form. Include source layout/returns, camera-denied alternatives, link import, server catalog and paired-scan journeys when changing this flow.

Tap `add-watch-reticle` to switch Square/Circle. Both shapes stay centered on the full screen; the choice persists through source navigation and the caseback step within the current Add Watch session.


Add by hand has two steps (0107). Open `add-watch-manual`, enter `field-brand` and `field-model`, optionally expand `manual-add-reference`, then `manual-continue`. Ownership retains `field-cost`, conditions, box/papers and story. `manual-add-value` reveals `field-value`; no price is filled from suggestions. `manual-edit-identity` preserves the draft. The manual journeys listed in the verification skill cover custom/cached names, photo, exact values, large text and close/discard behavior.


Scan atelier (0108): `testScanPriceSearchCompletesBeforeOwnership` captures reading, reveal, the dedicated `scan-price-search-title` screen, result, ownership and saved in both appearances. Pending pricing exposes `scan-price-cancel` / `scan-price-back`, not amounts or Save. `testScanSaysWhenItIsStillLookingForAPrice` checks cancellation, `scan-price-retry`, identity preservation and a genuinely unpriced save. Result CTA is Continue, or Continue without a price when no estimate exists. Inspect whole watches, story wrapping, aligned evidence, reachable actions and unchanged unconfirmed-reference copy. The `price-ready` fixture delays only test responses; production has no minimum display duration. Run the existing image-gate, paywall, no-estimate, large-text and matched/manual ownership regressions.


Rejected price access (0110): `testScanPriceAccessFailureOpensPaywall` verifies that cached paid access cannot strand a Free server account on an error. Close reveals Save to collection beneath Find the price. Save opens ownership details and saves no valuation; Find the price explicitly reopens the paywall. `testScanPricePurchaseWithDelayedAccessDoesNotReopenPaywall` prevents repeat paywalls after purchase; purchase/restore completion is explicit rather than inferred from cached access.
