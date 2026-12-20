# Collection

## Sub-features

- Onboarding hook: "See what your collection is worth", "Get Started", and "Explore Demo Collection".
- First-watch flow: sample cards, PhotosPicker, manual entry, identification result, paywall, then Collection.
- Empty state: "See what your collection is worth", with an "Add a watch" action.
- Add a watch: the toolbar "Add" button (accessibility label "Add a watch") opens the photo / sample / manual sheet.
- Portfolio header: "Portfolio value", a "Sample data" badge, cost, and P&L in integer cents.
- Watch list: rows with artwork, the watch name, and latest value. Tapping a row opens the watch detail screen, titled "Watch".

## How to get to it (user POV)

Launch the app. Complete onboarding, tap Explore Demo Collection, or launch with `-UITestSkipOnboarding`. The Collection tab is selected by default.

## Driving it with XCUITest

```swift
app.launchArguments = ["-UITestMode"]
app.launch()
app.buttons["hook-get-started"].tap()
// answer the three questions, tap a sample watch, save, continue free
XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
```

Covered by `testOnboardingHookQuestionsAhaPaywallAndCollection` and `testExploreDemoCollectionLandsOnCollection`.

## Gotchas

- Adding a watch emits `watch_added` through `EventLogger`. UI tests do not assert events.
- The "Add a watch" label appears on the toolbar button and on the empty-state action. Use the toolbar button when both are on screen.
- After the first onboarding win, a notification sheet may appear. Dismiss it with `notification-not-now`.
