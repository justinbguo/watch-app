# Collection

## Sub-features

- Onboarding hook: collectible watch showcase, "See what your collection is worth", "Get Started", and "Explore Demo Collection".
- Data-driven questions from `OnboardingFlow`: watch count, frustrations, buy location, buy frequency, price range, makers, and yearly collect target, with validation slides and a "Personalizing your experience" step before the first watch.
- First-watch flow: sample cards, PhotosPicker, manual entry, identification result, `$/mo` paywall, optional 35%-off rescue paywall, then Collection.
- Empty state: "See what your collection is worth", with an "Add a watch" action.
- Add a watch: the toolbar "Add" button (accessibility label "Add a watch") opens the photo / sample / manual sheet. If the current plan is at its watch cap (Free 3, Standard 10, Premium unlimited), the paywall opens with that limit.
- Portfolio header: hero balance (`portfolio-value`), a single delta line (`portfolio-gain-loss`) such as `+$1,050 (+10.7%) Past year`, a full-bleed chart with no axes, and a quiet `Sample data` caption. Range pills: `1M`, `3M`, `6M`, `1Y`, `ALL`. Drag the chart to scrub; the hero shows that date and value, then returns to the live total on release.
- Sort: Value, Gain/Loss, Recently Added, Brand. Search appears when the collection has more than one watch.
- Watch rows: large collectible artwork, brand, model, reference, estimated value, and gain/loss. Tapping a row opens the watch detail screen, titled "Watch".
- Watch detail: hero artwork, value over time, cost basis, gain/loss, box/papers badges, purchase date, notes, Edit Watch, Delete Watch confirmation, and Wear log (`Log wear today`, count, recent history).

## How to get to it (user POV)

Launch the app. Complete onboarding, tap Explore Demo Collection, or launch with `-UITestSkipOnboarding`. The Collection tab is selected by default.

## Driving it with XCUITest

```swift
app.launchArguments = ["-UITestMode"]
app.launch()
app.buttons["hook-explore-demo"].tap()
XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
app.buttons["portfolio-range-ALL"].tap()
app.staticTexts["Rolex Submariner"].firstMatch.tap()
XCTAssertTrue(app.navigationBars["Watch"].waitForExistence(timeout: 5))
app.buttons["log-wear-today"].tap()
app.buttons["watch-edit"].tap()
```

Covered by `testOnboardingHookQuestionsAhaPaywallAndCollection`, `testExploreDemoCollectionLandsOnCollection`, `testCollectionChartRangeSwitching`, `testWatchDetailWearLogAndEdit`, `testEmptyCollectionAndWishlistShowPrompts`, `testFreeCapOpensPaywallOnAddWatch`, `testPrimaryPaywallDismissShowsRescueThenContinueFree`, and `testRescuePaywallClaimRecordsDiscountedStandard`. The onboarding journey taps `question-continue` and `validation-continue` through frustrations, buying habits, yearly target, and `Personalizing your experience`. After the primary paywall, tests tap `paywall-not-now` and then `rescue-continue-free`.

## Gotchas

- Adding a watch emits `watch_added` through `EventLogger`. UI tests do not assert events.
- The "Add a watch" label appears on the toolbar button and on the empty-state action. Use the toolbar button when both are on screen.
- After the first onboarding win, a notification sheet may appear. Dismiss it with `notification-not-now`.
- The primary paywall no longer has `paywall-continue-free`. Abandon with `paywall-not-now`, then leave the rescue offer with `rescue-continue-free`.
- Demo Collection seeds three watches. Default sort is Recently Added, so Rolex may sit below the fold. Scroll or use `firstMatch` before tapping the row.
- Wear log entries persist in the local JSON store. They are client-only; there is no `wear_logs` table yet.
