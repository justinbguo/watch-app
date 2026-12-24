# Collection

## Sub-features

- Onboarding hook: collectible watch showcase, "See what your collection is worth", "Get Started", and "Explore Demo Collection". The hero stays below the status bar, and the five-watch strip fits the viewport.
- Data-driven questions from `OnboardingFlow`: collector goal, favorite brand, collecting years, price-check frequency, and buy locations, with a progress bar and inline back button after welcome. Titles stay pinned above the scrolling options.
- Mock scan demo keyed to the favorite brand: Try Identify, Identifying, Result Reveal, social proof, then "Personalizing your experience", Monthly vs Annual `$/mo` paywall, optional 35%-off Annual rescue paywall, then Collection.
- Empty state: "See what your collection is worth", with an "Add a watch" action. Collection has no title header.
- Log a wear: the `What are you wearing?` card (`collection-log-wear`) sits under the chart range pills and shows the last worn watch. The full-screen flow picks a watch (`log-wear-watch-<brand>`, then `log-wear-next`), takes an optional wrist shot (`log-wear-shutter`), then an optional description (`log-wear-note`), and can post to the Feed (`log-wear-post`), locked or not. `log-wear-save` closes it.
- Add a watch: the bare `plus` (`collection-add`) sits left of the view switcher. Add Watch opens a full-bleed Halide camera HUD (`add-watch-camera-stage`, `Align watch dial`). Search (`add-watch-open-search`) stays one tap away, and its top-right `plus` (`enter-manually`) opens the manual form. Demo collections do not count toward the Free cap. If the collector already owns the plan cap (Free 3, Monthly or Annual 10), the paywall opens with that limit. The first owned watch replaces a demo collection.
- Share: `Share` (`collection-share`) sits right of the view switcher when the collection has at least one watch. It opens the full-screen `collection-share-popup` studio on pure black with a floating content-height `collection-share-card`, `collection-share-value`, `collection-share-privacy`, `collection-share-edit`, `collection-share-editor`, `collection-share-action`, and `collection-share-close`. Hide values removes `collection-share-value` from the poster while the Collection header total can stay on screen behind the studio. Empty collections hide the share action.
- Portfolio header: hero balance (`portfolio-value`) sits below the top safe area, optional quiet `Demo` pill (`collection-demo-pill`) on demo collections, a single delta line (`portfolio-gain-loss`) such as `+$1,050 (+10.7%) Past year`, a full-bleed chart with no axes, and Editorial Rail timeframes `1M`, `3M`, `6M`, `1Y`, `ALL`. Drag the chart to scrub; the hero shows that date and value, then returns to the live total on release. There is no collapsing pinned header.
- Sort: Editorial Rail tabs for Value, Gain/Loss, Recent, Brand sit in a horizontal strip. The `plus`, view-mode toggle, and Share icon sit at the trailing edge. The view-mode button cycles list, two-column, and three-column layouts.
- Watch rows: shared `WatchListRow` with 84×84 artwork, single-line Brand + Model, fixed mono reference, estimated value, and gain/loss. Rows use `watch-row-<brand>`. Grid cards use `watch-card-<brand>` on portrait-square 2-column tiles and square 3-column tiles, with the watch cutout filling nearly the full tile height. Tapping a row or card opens Watch Detail with a bare `watch-detail-back` chevron and no `Watch` title.
- Watch detail: single-line Brand + Model (`watch-detail-name`, for example `Rolex Submariner`), mono reference, estimated value and delta, maker logo, a full-width scrubbable chart (`watch-valuation-chart`, date `watch-chart-selection`), timeframes (`watch-range-1Y`), then detail rows for Box, Papers, and Reference match. Pencil (`watch-edit`) and trash (`watch-delete`) icons sit top-right. Wear log is gone.
- Add search: `add-watch-search`, results `add-watch-catalog-<id>`, `add-watch-search-back`, and `enter-manually`. Confirm Watch shows the watch's own estimated value, read-only Brand / Model / Reference / Estimated value after a match, and editable Purchase price and Notes. Identifying (`building-title`) uses the shared chart shimmer and three step rows, then Result Reveal (`scan-result-continue`) before Confirm Watch.

## How to get to it (user POV)

Launch the app. Complete onboarding, tap Explore Demo Collection, or launch with `-UITestSkipOnboarding`. The Collection tab is selected by default.

## Driving it with XCUITest

```swift
app.launchArguments = ["-UITestMode"]
app.launch()
app.buttons["hook-explore-demo"].tap()
XCTAssertTrue(app.descendants(matching: .any)["portfolio-value"].waitForExistence(timeout: 5))
app.buttons["portfolio-range-ALL"].tap()
app.descendants(matching: .any)["watch-row-Rolex"].tap()
XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
app.buttons["watch-edit"].tap()
XCTAssertTrue(app.descendants(matching: .any)["edit-watch-popup"].waitForExistence(timeout: 5))
```

Covered by `testOnboardingHookQuestionsAhaPaywallAndCollection`, `testExploreDemoCollectionLandsOnCollection`, `testCollectionAddOpensHeaderlessBrandCatalog`, `testCameraFirstAddWatchSwitchesToSearchAndCatalog`, `testCollectionChartRangeSwitching`, `testCollectionSwitchesToThreeColumnGrid`, `testShareCollectionPopupOpensAndDismisses`, `testWatchDetailAndEdit`, `testLogWearCountsOnWatchDetailAndPostsToFeed`, `testConfirmWatchKeepsMatchedIdentityReadOnly`, `testManualConfirmWatchKeepsIdentityEditable`, `testEmptyCollectionAndWishlistShowPrompts`, `testFreeCapOpensPaywallOnAddWatch`, `testPrimaryPaywallDismissShowsRescueThenContinueFree`, and `testRescuePaywallClaimRecordsDiscountedStandard`. The onboarding journey taps `question-continue` through goal, brand, years, price checks, and buy locations, then `scan-watch` (`Identify`), `scan-result-continue`, `social-proof-continue`, and `personalizing-title` (`Personalizing your experience`). After the primary paywall, tests tap `paywall-close` and then `rescue-close`.

## Gotchas

- Adding a watch emits `watch_added` through `EventLogger`. UI tests do not assert events.
- Empty Collection uses `collection-empty-add`. A filled Collection uses the bare `collection-add` icon and shows `collection-log-wear` and `collection-share`. `-UITestMode` resets Collection to list rows.
- After the first onboarding win, a notification pop-up may appear. Dismiss it with `notification-not-now`.
- The primary paywall no longer has `paywall-continue-free` or `paywall-not-now`. Abandon with `paywall-close`, then leave the rescue offer with `rescue-close` or `rescue-continue-free`.
- Demo Collection seeds three watches. Default sort is Recently Added, so Rolex may sit below the fold. Scroll before tapping `watch-row-Rolex`.
- Demo watches are sample data. `Add Watch` on a demo collection opens the camera. Free-cap journeys tap `add-watch-open-catalog` and add three owned watches through the catalog before expecting the paywall.
- A watch counts one wear per day. Logging it again the same day edits the description. There is no `wear_logs` table.
- `-UITestMode` skips the Soft Tuck splash overlay so journeys start on onboarding or the tab shell.
