# Collection

## Sub-features

- Onboarding hook: collectible watch showcase, "See what your collection is worth", "Get Started", and "Explore Demo Collection".
- Data-driven questions from `OnboardingFlow`: collector goal, favorite brand, collecting years, price-check frequency, and buy locations, with a progress bar and inline back button after welcome.
- Mock scan demo keyed to the favorite brand: Try this watch, Identifying, scan result, social proof, then "Personalizing your experience", Monthly vs Annual `$/mo` paywall, optional 35%-off Annual rescue paywall, then Collection.
- Empty state: "See what your collection is worth", with an "Add a watch" action. Collection has no title header.
- Add a watch: the full-width `Add Watch` bar (`collection-add`, accessibility label "Add a watch") sits under the chart range pills and opens the headerless brand-segmented catalog. Demo collections do not count toward the Free cap. If the collector already owns the plan cap (Free 3, Monthly or Annual 10), the paywall opens with that limit. The first owned watch replaces a demo collection.
- Portfolio header: hero balance (`portfolio-value`), optional `Demo` pill (`collection-demo-pill`) on demo collections, a single delta line (`portfolio-gain-loss`) such as `+$1,050 (+10.7%) Past year`, a full-bleed chart with no axes, and compact Soft Enamel Bevel range pills `1M`, `3M`, `6M`, `1Y`, `ALL`. Drag the chart to scrub; the hero shows that date and value, then returns to the live total on release. There is no collapsing pinned header.
- Sort: compact Soft Enamel Bevel pills for Value, Gain/Loss, Recently Added, Brand. Search expands from `collection-search-button` when the collection has more than one watch.
- Watch rows: shared `WatchListRow` with 52×52 artwork, single-line Brand + Model, fixed mono reference, estimated value, and gain/loss. Rows use `watch-row-<brand>`. Tapping a row opens the watch detail screen, titled "Watch".
- Watch detail: hero artwork, single-line Brand + Model (`watch-detail-name`, for example `Rolex Submariner`), value over time, cost basis, gain/loss, box/papers badges, purchase date, notes, Edit Watch, Delete Watch confirmation, and Wear log (`Log wear today`, count, recent history).
- Add catalog: headerless sheet with `brand-segment-tabs`, 2-column line cards (`catalog-line-<brand-line>`), reference drill-in, `add-watch-search`, `add-watch-camera`, and `add-watch-close`.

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
XCTAssertTrue(app.navigationBars["Watch"].waitForExistence(timeout: 5))
app.buttons["log-wear-today"].tap()
app.buttons["watch-edit"].tap()
```

Covered by `testOnboardingHookQuestionsAhaPaywallAndCollection`, `testExploreDemoCollectionLandsOnCollection`, `testCollectionAddOpensHeaderlessBrandCatalog`, `testCollectionChartRangeSwitching`, `testWatchDetailWearLogAndEdit`, `testEmptyCollectionAndWishlistShowPrompts`, `testFreeCapOpensPaywallOnAddWatch`, `testPrimaryPaywallDismissShowsRescueThenContinueFree`, and `testRescuePaywallClaimRecordsDiscountedStandard`. The onboarding journey taps `question-continue` through goal, brand, years, price checks, and buy locations, then `scan-watch`, `scan-result-continue`, `social-proof-continue`, and `personalizing-title` (`Personalizing your experience`). After the primary paywall, tests tap `paywall-close` and then `rescue-close`.

## Gotchas

- Adding a watch emits `watch_added` through `EventLogger`. UI tests do not assert events.
- Empty Collection uses `collection-empty-add`. A filled Collection uses the full-width `collection-add` bar.
- After the first onboarding win, a notification sheet may appear. Dismiss it with `notification-not-now`.
- The primary paywall no longer has `paywall-continue-free` or `paywall-not-now`. Abandon with `paywall-close`, then leave the rescue offer with `rescue-close` or `rescue-continue-free`.
- Demo Collection seeds three watches. Default sort is Recently Added, so Rolex may sit below the fold. Scroll before tapping `watch-row-Rolex`.
- Demo watches are sample data. `Add Watch` on a demo collection opens the catalog. Free-cap journeys add three owned watches through the catalog before expecting the paywall.
- Wear log entries persist in the local JSON store. They are client-only; there is no `wear_logs` table yet.
- `-UITestMode` skips the Soft Tuck splash overlay so journeys start on onboarding or the tab shell.
