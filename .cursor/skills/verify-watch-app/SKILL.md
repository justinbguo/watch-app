---
name: verify-watch-app
description: Drive the WatchApp iOS app (SwiftUI, apps/ios) in the iPhone simulator through its XCUITest target, capture screenshots as proof, and clean up. Use when you change any screen under apps/ios/WatchApp/Features or the tab shell, or when asked to prove the app still works end to end.
---

# Verify WatchApp (iOS)

The app runs on `LocalWatchAppService`, so no backend or API keys are needed. `-UITestMode` turns `CloudSync` and `FeedSync` off. To test sync against a local stack, set `TEST_RUNNER_SUPABASE_TEST_URL` and `TEST_RUNNER_SUPABASE_TEST_KEY`, then run `WatchAppTests/CloudSyncTests`; `testLiveSupabaseRoundTrip` skips without them. The UI test target `WatchAppUITests` launches the real app, walks onboarding or the main tabs, and attaches screenshots. Feature maps live in `features/`. The home-screen App Icon is `timebox-appicon-1024.png` in `AppIcon.appiconset`; UI journeys do not capture the SpringBoard icon. Cold start uses `LaunchBackground` `#006039` and `LaunchLogo` (`@1x` 168 px, `@2x` 336 px, `@3x` 504 px) so the launch cube matches the 168 pt `SplashOverlay`, both centered on the full screen; `-UITestMode` skips the SwiftUI splash overlay, so record the simulator on a normal launch to check the spin, burst, pause, and return.

The Xcode project is generated from `apps/ios/project.yml`. If a new Swift file is missing from the build, run `apps/ios/scripts/generate-project.sh` and retry. Do not hand-edit `project.pbxproj`.

Unit tests, including `SchemaContractTests`, `FeedProfileServiceTests`, `FeedSocialTests`, `FeedSyncTests`, `FeedMediaTests`, `LocalStoreResilienceTests`, `WatchArtworkAssetTests`, `OnboardingFlowTests`, `CatalogBrandMappingTests`, `PricingCatalogTests`, `ProfilePreferencesTests`, `FlatButtonTests`, `BrushedSteelButtonTests`, `HairlineGhostButtonTests`, `StudioWatchTileProportionTests`, `WatchNameFormattingTests`, `WishlistWatchTests`, `WishlistDiscoveryTests`, `WatchCatalogTests`, `ConfirmWatchPresentationTests`, `MessagingStoreTests`, `LiveMessagingStoreTests`, `CollectionViewModeTests`, `CollectionShareRendererTests`, `WatchScanFlowTests`, demo-cap coverage in `CollectionWishlistServiceTests`, chart formatting coverage in `PortfolioAggregatorTests`, Feed preview-gate coverage in `FeedProfileServiceTests`, market-pricing fallback coverage in `MarketPricingTests`, paywall / reminder copy coverage in `PricingCatalogTests`, and StoreKit purchase / entitlement refresh coverage in `PurchaseCoordinatorTests`, live in `WatchAppTests`. GitHub Actions runs `WatchAppTests` on every pull request (`.github/workflows/ios-ci.yml`). This skill covers UI verification.

## Scope

Use the task's worktree and committed dependency base from `docs/development.md`. `make check` runs unit/schema tests; `make check SCOPE=ui BASE=origin/main` runs the existing affected-journey harness, including pending changes. Keep shared verification files owned by one task during parallel work. Workflow-only changes use `make check SCOPE=workflow`; they do not require simulator journeys. Update this guidance only when verification changes, and keep product/design details in their canonical docs (decision 0111).

Local pricing-lab changes under `tools/scan-lab` use `deno task test` there. For the Exa pilot, also run `deno task exa:plan`; live smoke/comparison runs and `exa:lookup` need local keys and independent listing audits as described in its README and decision 0095. Verify that cached or failed `/contents` statuses cannot become live price evidence. Consult Exa's `build-with-exa` skill when changing API requests. Lab-only changes do not require simulator journeys. Also cover body-reference evidence, variant conflicts/unknowns, distinct extraction failures, partial logs, URL deduplication and targeted-site fallback; never relax freshness or seller diversity to raise coverage. Source-study tests must verify default blocklists, explicit research exceptions, auction separation, and eBay aggregate-only persistence. Grailzee sold-comparable tests also cover explicit sold versus bid-only outcomes, quote/amount/date grounding against a separate live text fetch, future/stale dates, variant/reference conflicts, conservative duplicate handling, unknown fees, and partial failures. Run `deno task exa:sold CASES.json` for an unpaid plan before a credentialed `--live` check.

Verify only what the change can affect. The helper picks the journeys from the diff:

- A screen file runs the journeys listed for it in `SCREENS` (`scripts/affected-tests.py`).
- A shared file (`DesignSystem/`, `Models/`, `Services/`) is traced from the changed symbol to the screens that use it.
- The app shell, build settings, changes it cannot trace, and shared changes that reach more than a third of the journeys run `SMOKE`: the ten core screens, one scan and save, and one edit.
- A migration runs `SchemaContractTests`. An Edge Function runs `WatchScanTests`. Neither runs a journey.
- `--all` runs every journey. Use it before a release.
- A docs-only change runs nothing.

Read the reasons it prints. If a journey you expect is missing, fix `SCREENS`. Add every new screen and journey there. Tracing matches names in text, so a common name can select too much.

## Launch

The test run is the launch. `xcodebuild test` builds the app, boots a simulator if needed, installs the app, and starts the test bundle.

Launch arguments:

- `-UITestMode` resets the local JSON store so each test starts clean.
- `-UITestSkipOnboarding` marks onboarding complete and opens the tab shell.
- `-UITestCollectionCount N` seeds N sample watches on the unlimited plan. It needs `-UITestMode`.
- `-UITestScan <name>` scripts the photo scan with no server. Names: `sure`, `pending`, `no-estimate`, `pricing`, `choose`, `unlisted`, `unknown`, `glare`, `blur`, `offline`, `daily-limit`. It needs `-UITestMode`. The shutter then sends a drawn photo through the real crop and checks. Without it, the shutter picks a sample Submariner. Debug builds only.
- `-UITestFreePlan` keeps those seeded watches on the Free plan. Use it to start at or near the 10-watch cap.
- `-UITestMessagingSendFails` makes mock sends land as failed so the thread can show `Couldn't send. Tap to retry.` It needs `-UITestMode`.

Tab and Feed tests pass both arguments. The onboarding tests pass only `-UITestMode`.

Run the helper (see Helpers). It needs full permissions. The sandbox blocks CoreSimulator.

## Doctor

If Tester controls says `Server: none` on a normal Debug launch, configure the gitignored `apps/ios/Secrets.xcconfig` from its example and rebuild. Debug includes it through `Configuration/Debug.xcconfig`, and Info.plist expands the URL/public anon key. Inspect the built URL and key presence without printing the key. Release must not inherit this file. XCTest and `-UITestMode` deliberately ignore the connection, so UI tests still show no server and stay offline.

Run this first when a run fails or looks wrong:

1. `xcodebuild -version` prints a version.
2. `xcrun simctl list devices available` lists an iPhone. The helper uses `WATCH_SIM` when that device exists, otherwise the first available iPhone.
3. `apps/ios/WatchApp.xcodeproj` lists the `WatchApp`, `WatchAppTests`, and `WatchAppUITests` targets: `xcodebuild -list -project apps/ios/WatchApp.xcodeproj`.
4. If sources were added and the project looks stale, run `apps/ios/scripts/generate-project.sh`.

## Drive

The harness is XCUITest (`apps/ios/WatchAppUITests/WatchAppUITests.swift`). Selectors:

- Tabs: `app.buttons["tab-collection" | "tab-wishlist" | "tab-feed" | "tab-leaderboard" | "tab-profile"]` (VoiceOver labels remain Collection, Wishlist, Feed, Leaderboard, Profile)
- Tab headers: Wishlist and Feed keep `tab-header-wishlist` and `tab-header-feed`. Profile keeps `tab-header-profile` on the avatar / name / gear row and has no `Your Profile` title. Collection has no title header; land on `portfolio-value`, `collection-add`, or `collection-empty-add`. Tab roots no longer use a system navigation title. Watch Detail has no `Watch` title; land on `watch-detail-name`. Back is the bare `watch-detail-back` chevron. Compose is a full-screen pop-up titled `New post`, not a navigation title.
- Collection rows: `watch-row-<brand>` (for example `watch-row-Rolex`). Rows show a single-line Brand + Model such as `Omega Speedmaster Professional`.
- Feed gate: locked Feed first shows preview posts such as `Maya Chen`. Scroll to the end of the teaser (`feed-gate-invite`) until the invite tray opens, then `app.staticTexts["Unlock the Feed"]`, `Friend 1` / `Friend 2` / `Friend 3`, `feed-copy-invite`, `feed-redeem`, `feed-invite-close`, `feed-messages`. The tray appears only while Feed is the active tab.
- Feed unlocked: `feed-compose`, `feed-compose-caption`, `feed-compose-publish`, `feed-post-menu-@maya.wrist`, `feed-message-@maya.wrist`, `feed-report-submit`, `feed-block-confirm`
- Post and comments: `feed-post-<handle>`, `feed-comment-<handle>`, `feed-author-<handle>`, title `Post`, `comment-composer-input`, `comment-composer-send`, `mention-suggestion-<handle>`, `comment-reply-<handle>`, `comment-like-<handle>`, `comment-menu-<handle>`, `comment-author-<handle>`, `comment-more-replies`, `comment-body`, and `post-detail-unlock` while locked
- Collector profile: `collector-value`, `collector-name`, `collector-handle`, `collector-message`, `collector-edit` (yours), `collector-menu` (others), `collector-follow`, `collector-followers`, `collector-following`, `collector-tab-collection`, `collector-tab-wishlist`, `collector-tab-posts`. Yours opens from `profile-public` in Settings.
- Follow list: `follow-tab-followers`, `follow-tab-following`, `follow-row-<handle>`, `follow-<handle>`, `follow-list-empty`
- Your own post: `feed-post-menu-<handle>` or `profile-post-menu`, then `Edit Post` or `Delete Post`, then the `Delete Post` alert button
- Notifications: `feed-notifications` (label ends in `, unread`), `notification-like`, `notification-comment`, `notification-reply`, `notification-mention`, `notification-follow` (the row), and `notification-actor-<kind>` (the name, which opens the profile). Create some with `tester-feed-activity` or `tester-add-follower` in Settings.
- Leaderboard: `tab-leaderboard`, `tab-header-leaderboard`, `leaderboard-my-rank` (`#N` or `Not ranked`), `leaderboard-row-<handle>`.
- Unlock flow: tap `tester-simulate-friend` in the tray three times (Debug builds).
- Feed blocked empty: `feed-manage-blocked`, `feed-empty-compose`
- Messages: `feed-messages`, inbox title `Messages`, `messages-search`, `message-thread-@maya.wrist`, `message-thread-@julian.collects`, `message-thread-header`, `message-thread-menu`, `message-report`, `message-composer-input`, `message-composer-send`, `message-react-🔥`, `message-retry`, `message-watch-context`
- Collection: `collection-log-wear` (the whole `What are you wearing?` card; its value is the last-worn caption), `collection-add` (bare `plus` left of the view switcher), `collection-share` (bare icon right of the view switcher), `collection-empty-add`, `collection-demo-pill`, `collection-view-switcher` (one cycling button at the trailing edge; tap to move list → two-column → three-column → list), `watch-card-<brand>` (two-column captions read Brand + Model on one line; three-column captions may wrap to two lines), `collection-share-popup`, `collection-share-card`, `collection-share-value`, `collection-share-privacy`, `collection-share-edit`, `collection-share-editor`, `collection-share-action`, `collection-share-close`. After the one-time Free reveal, `saved-collection-total` shows the unblurred total, `saved-done` opens the paywall once, then `price-unlock` is the quiet lock beside the blurred Collection total. There is no `Unlock` pill. The chart stays visible. A row tap still opens Watch Detail.
- Add Watch: opens directly into the camera; a centered shutter sits above `add-watch-source-url`, `add-watch-library`, `add-watch-open-search`, `add-watch-manual`. The camera uses the Halide HUD `add-watch-camera-stage`, caption `Center the dial`, `add-watch-shutter`, `add-watch-open-search`, `add-watch-torch`, `add-watch-close`. Search: `add-watch-search`, `add-watch-search-back`, `enter-manually` (top-right `plus`), and no `add-watch-close`.
- Log Wear: `log-wear-popup`, `log-wear-title`, `log-wear-watch-<brand>`, `log-wear-next`, `log-wear-back`, `log-wear-shutter`, `log-wear-photo-pick`, `log-wear-photo-preview`, `log-wear-retake`, `log-wear-note`, `log-wear-post` (value `Checked` / `Not checked`, disabled once posted), `log-wear-save`, `log-wear-close`.
- Paywall: `paywall-title`, `paywall-timeline`, `paywall-annual`, `paywall-monthly`, `paywall-start-trial`, `paywall-close`, `paywall-limit-context`, `paywall-restore`, `paywall-terms`, `paywall-privacy`. Primary prices read `$4.16/mo` / `Billed $49.99/year`, `$9.99/mo` / `Billed monthly`, and Lifetime `$149.99`. Annual shows a `Save 58%` pill and stays selected above the quiet Monthly anchor. All three plan cards stay hittable above the sticky trial CTA without scrolling. The trial CTA sits above compact footer copy. A failed purchase shows `paywall-purchase-error` in that footer slot. Dismiss with the bare top-right `xmark` (`paywall-close`).
- Rescue paywall: starts wrapped with `rescue-wrapped-title`, `rescue-gift`, and `rescue-open`. After opening: `rescue-title`, `rescue-save-badge`, `rescue-annual`, `rescue-annual-monthly`, `rescue-claim`. `rescue-close` works in both states and continues free.
- Note tags on Confirm Watch: `note-<name>` (marketplaces and custom tags too), `note-new`, `note-new-field`, `note-new-add`.
- Onboarding: `hook-apple` (UI tests get a stand-in that shares the name "Sam Lee"), `hook-get-started` (only when already signed in), `onboarding-back`, `scan-start`, `scan-result-continue`, `years-<case>`, `size-box` (drag), `size-save`, `size-insight-percent`, `size-insight-continue`, `brand-<name>`, `brand-insight-title`, `brand-insight-continue`, `worth-<catalogID>`, `worth-total`, `worth-continue`, `alerts-buy`, `alerts-sell`, `alerts-deal`, `alerts-continue`, `frequency-<case>`, `tracked-dial` (drag), `tracked-save`, `price-time-amount`, `price-time-continue` (skipped at 0 prices), `community-like`, `community-continue`, `ratings-continue`, `name-field`, `username-field`, `name-save`, `birthday-save` (off until a wheel moves), `birth-year`, `birth-year-continue`, `goal-<case>`, `goal-plan-title`, `goal-plan-continue`, `personalizing-title`, `paywall-close`, then `rescue-close`. Choice and brand rows advance on one tap. After a trial starts: `notification-enable`, `notification-not-now`. Collection shows `collection-setup` and `collection-setup-dismiss`.
- Collection chart: `portfolio-value`, `portfolio-gain-loss`, `portfolio-chart`, ranges `portfolio-range-1M`, `portfolio-range-3M`, `portfolio-range-6M`, `portfolio-range-1Y`, `portfolio-range-ALL`. Default range label is `Past year`. Drag the chart to scrub; the hero value and date update while the finger is down.
- Watch detail: `watch-detail-name` reads a single-line Brand + Model such as `Rolex Submariner`. `watch-detail-value` and `watch-detail-gain` sit under the reference. When prices are locked, the market price blurs beside one quiet lock, the sparkline stays visible, and `watch-detail-cost` stays visible. `watch-valuation-chart` spans the sheet; drag it to swap the price and show `watch-chart-selection` (date) while the finger is down. Timeframes are `watch-range-1M` through `watch-range-ALL`. Box, Papers, and Reference match live in Details. Header icons: `watch-edit`, `watch-delete`. Wear log controls are gone.
- Photo scan: `scan-prompt-title`, `scan-prompt-retake`, `scan-prompt-try-again`, `scan-prompt-use-anyway`, `scan-prompt-search`, `scan-prompt-manual`. A choice between models: `scan-option-<model id>`, `scan-choose-none`. Reference: `scan-result-reference`, `scan-reference-note`, `reference-field`, `reference-save`. In the `sure` fixture only 126300 has its own price. Result: `scan-result-name`, `scan-result-value` (reads `No estimate yet` without one and `Looking for a price` during a search), `scan-result-sample` (`based on 18 listings`), `scan-result-rationale`, `scan-result-fun-fact`, `scan-result-fix`, `scan-result-continue`. Confirm Watch for an unlisted scan: `aha-unlisted-note`; the estimate stays on the preceding paid result. Links to the listings behind an online price: `price-sources`. How a price was found: `price-report-open`, `price-report-title`, `price-report-watch`, `price-report-dial`, `price-report-note`, `price-report-server` (debug builds), `price-report-retry`, `price-report-close`. Server name in Settings (debug builds): `tester-server`. Reference tray: `reference-title`, `scan-option-<reference id>`, `reference-field`, `reference-save`, `reference-different`, `reference-close`. A saved watch with no value: `watch-detail-no-value`, and `portfolio-value` reads `No estimate yet` when no watch has one. `eachAppearance(_:_:)` runs a scan in Light and Dark.
- Confirm Watch: matched catalog picks show read-only `field-brand`, `field-model`, `field-reference`, and `field-value`, plus editable `field-cost` and `field-notes`. `aha-watch-value` is a hint until a price is typed, then the gain. Condition chips are `condition-<name>`. Tag chips are `note-<text>`. The price field groups thousands when it loses focus. `Enter manually` keeps identity fields editable. There is no `Your first watch` title.
- Wishlist: always-alive discovery. Header `tab-header-wishlist`, `wishlist-search-button`. Tabs: `wishlist-discovery-tabs`, `wishlist-tab-For-you`, `wishlist-tab-Saved`, `wishlist-tab-All`, `wishlist-tab-Grand-Seiko`. Cards open the detail page: `wishlist-discover-grand-seiko-snowflake`, or `wishlist-row-Grand Seiko` on Saved. Hearts save and remove: `wishlist-heart-grand-seiko-snowflake`, `wishlist-row-heart-Grand Seiko` (`isSelected` when saved). `wishlist-toast` shows `wishlist-set-target` or `wishlist-undo-remove` for 4 seconds. The detail page shares the `watch-detail-*` and `watch-range-*` identifiers and adds `wishlist-detail-heart`, `wishlist-price`, `wishlist-target-caption`, `wishlist-notes`, `wishlist-save` (only when unsaved or edited), and `move-to-collection-Grand Seiko` (only when saved), which opens `wishlist-move-popup` with `move-confirm`. If a brand tab is off-screen, drag `wishlist-discovery-tabs` until it is hittable.
- Profile: `tab-header-profile`, `profile-settings`, `profile-stat-value`, `profile-followers`, `profile-following`, `profile-tab-collection`, `profile-tab-wishlist`, `profile-tab-posts`, `profile-watch`, `profile-wishlist-watch`. Settings (navigation title `Settings`, no tab bar) holds `profile-upgrade`, `profile-membership-copy`, `profile-appearance`, `profile-blocked-users`, `profile-delete-account`, and every `tester-*` control. Use `openSettings()` and `leaveSettings()`. Also `profile-edit`, `profile-edit-title`, `profile-save`, `profile-delete-account`, `profile-font-licenses`, `tester-feed-0`, `tester-feed-2`, `tester-feed-3`, `tester-load-demo`. Plan labels read `Free plan · up to 10 watches`, `Annual plan`, `Monthly plan`, or `Annual plan rescue`. `profile-upgrade` stays on the Upgrade button and is hidden on Lifetime; `profile-membership-copy` stays on the plan label. Edit Profile is a compact custom pop-up, not a navigation bar.

To cover a new feature, add a test method. Use `waitForExistence(timeout:)` for anything that appears after a tap. Attach a screenshot with `XCTAttachment` and `lifetime = .keepAlways`.

Feature recipes with more selectors: `features/README.md`.

## Evidence

Screenshots are attachments in the result bundle. The helper exports them to `$WATCH_VERIFY_OUT/<run-id>/screens/` (default `/tmp/watch-app-verify/<run-id>/screens/`). Each run also keeps `run.xcresult`, `xcodebuild.log`, and `summary.txt`.

Proof standards for this app:

- A UI test proves what the user sees. It does not prove side effects. Events (`AnalyticsEvent`) and persistence writes are covered by `WatchAppTests`. Schema drift is covered by `SchemaContractTests`.
- Capture the action and the resulting screen. A tab title alone is weak proof when the change is in the content.
- Read at least one exported PNG before you claim a visual change works.
- Run the pre-merge UI critique in `DESIGN.md` against those screenshots: hierarchy, spacing rhythm, contrast, copy, artwork, states, touch feel, and zero slop. Additive craft checks live in `.cursor/skills/swiftui-design-craft/SKILL.md` and stay subordinate to `DESIGN.md`.

## Cleanup

The helper shuts down the simulator only if this run booted it and `--keep` is off. It never kills processes by name. Evidence stays in `$WATCH_VERIFY_OUT`. Cleanup does not delete it.

## Helpers

Run from the repo root:

```bash
.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh              # uncommitted changes
.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --base main  # committed work too
.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --list       # preview, no run
.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --all        # every journey
.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only WatchAppTests --keep  # unit tests, simulator stays booted
.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only testWatchDetailAndEdit  # one journey
```

While you fix a failure, rerun only the failed test with `--only` (repeat it for more tests). Add `--keep` when another run follows, and leave it off the last run so the simulator shuts down.

Use the helper instead of a raw `xcodebuild test`. Runs from every worktree share `/tmp/watch-app-verify.lock`, so they queue instead of competing for CPU and the simulator. A raw `xcodebuild` skips that queue. Do not delete DerivedData to fix a failure before you read `xcodebuild.log`.

Each run includes `WatchAppTests` when app code changed. Use `--all` only when the user asks or before a release.

After a Share Collection change, render the posters and read the contact sheet:

```bash
.cursor/skills/verify-watch-app/scripts/share-mockups.sh           # 1-15 watches plus a contact sheet
.cursor/skills/verify-watch-app/scripts/share-mockups.sh --studio  # also the share screen at 1, 3, 6, 7, 9, 12, and 15
.cursor/skills/verify-watch-app/scripts/share-mockups.sh --open 9  # open the app with 9 watches
```

`--open` resets the app's local data in that simulator.

UI journeys run without a server, so they cannot show lag that sync causes. After a change to sync, `AppState` publishing, or the tab shell, measure both against a local Supabase:

```bash
.cursor/skills/verify-watch-app/scripts/perf-idle.sh <WatchApp.app> <supabase folder>        # syncs, requests, and CPU while idle; all should be near 0
.cursor/skills/verify-watch-app/scripts/perf-reel.sh <derived data folder> # main-thread load while photo identification waits 9 s for its answer
.cursor/skills/verify-watch-app/scripts/perf-drive.sh <derived data folder> <supabase folder> # main-thread load while a test taps and scrolls every tab
.cursor/skills/verify-watch-app/scripts/perf-busy.py <sample file> --top 40                   # which app functions used it
```

Set `WATCH_SIM` to pick a device and `WATCH_VERIFY_OUT` to change the evidence folder. The script exits non-zero when the tests fail.

## Gotchas

- Run with full permissions. The sandbox blocks CoreSimulator, and `simctl` and `xcodebuild` fail with `CoreSimulatorService connection became invalid`.
- The floating tab bar lives in `FloatingIconTabBar.swift`. Tests tap `tab-collection`, `tab-wishlist`, `tab-feed`, `tab-leaderboard`, and `tab-profile`. Renaming a tab identifier breaks the selectors. `RootTabView` keeps each tab mounted in a `ZStack`; inactive tabs are accessibility-hidden so queries hit the visible screen.
- `FeedView` previews the first three seeded posts until `isFeedUnlocked` is true. A fresh local store has zero accepted invites, so scrolling past the third post presents the Collector Pass Tray. Unlock from the tester controls in Settings (`tester-feed-3`) or by redeeming three friend codes.
- New `.swift` files under `WatchApp`, `WatchAppTests`, or `WatchAppUITests` are picked up when the project is regenerated from `project.yml`. Do not add them by editing `project.pbxproj`.
- `-UITestDemoCollection` opens the sample collection. `-UITestTour` turns on the first-run tour (`tour-title`, `tour-next`, `tour-close`), which UI tests skip by default.
- Cost basis on Watch Detail: `watch-detail-cost` opens `cost-field`, `cost-gain`, `cost-save`.
- First launch shows onboarding. Tab tests must pass `-UITestSkipOnboarding`.
- Delete Account is a two-step alert. Confirm both `Continue` and `Delete Account` before expecting the onboarding hook.
- Dismissing the primary paywall with `paywall-close` opens the 50%-off rescue paywall once. Continue to Free with `rescue-close`. The paywall pop-up does not swipe-dismiss, so the `X` stays the abandon path.


## Required front and caseback scan

Real photo scans require two captures before the photo-centered inspection page. `scan-photo-step` reads `1 of 2 · Front` then `2 of 2 · Caseback`; `add-watch-caseback-stage` marks the second camera and `scan-retake-front` clears both pictures. `captureCaseback()` waits for the second step before tapping the shared `add-watch-shutter`. Front glare/blur fixtures stop before it; using the front anyway still requires the back. `caseback-glare` covers preserving the front through a back retake; `caseback-reference` covers observed-reference pricing after the explicit paid action. `SCAN` in `affected-tests.py` includes the paired-capture journeys and a largest-Dynamic-Type capture check. Inspect front, caseback, warnings and reference-result screenshots. Backend tests cover paired payload validation, both images reaching primary/fallback, complete-reference corroboration, partial/serial/calibre rejection, brand aliases and contradictions. These fixtures prove wiring, not recognition accuracy on real watches.

Collection `watch-row-*` identifiers are 1×1 stage markers. Use `collectionWatchRow()` to tap Brand + Model text scoped to the Collection ScrollView (the inactive Profile also exposes watch names); tapping the marker can miss the NavigationLink. `scrollUntilClearOfTabBar()` starts its drag beside the list, below the interactive portfolio chart, so it scrolls instead of scrubbing the chart.

Scan tests that reopen saved market values call `enablePaidPlanForScanVerification()` through the existing tester controls. Free's first-watch reveal and paywall are covered by their own journey; a save test must not mistake that paywall for a broken row tap.


## Separate identification and paid pricing

Photo fixtures return no initial estimate. Assert the model, facts, artwork and `Find the price` before requesting pricing; `scan-result-value` must be absent. Paid journeys explicitly tap via `requestScanPrice()` before checking prices or reports. `testScanPricePaywallDismissalSavesWithoutValuation` covers Free in Light and Dark, reference corrections without pricing, one-close dismissal without rescue, `Save to collection`, and a saved watch without a valuation or second reveal paywall. The smoke selection includes this journey. Unit tests cover no free requests through pricing/report/relaunch paths and explicit subscriber requests. Server tests verify the effective entitlement gate fails closed. Inspect identification, paywall, dismissed result and paid result screenshots. Unlisted scans now also visit the result; Confirm Watch does not repeat the estimate.

`testScanPricePurchaseContinuesToEstimate` covers a successful paywall purchase resuming the requested price. The local HTTP harness grants fixture access through verified test webhooks, asserts Free receives 403 without search calls, and checks identification still returns no estimate after a cached price exists. An unpriced saved watch stays unpriced during market refresh; the Saved page shows `No estimate yet` instead of `$0`.

Scope Collection price-lock assertions to the ScrollView containing its watch-row marker: the mounted Profile tab also exposes `price-unlock`. Global single-element queries can fail on duplicate matches even when the correct screen is visible.

The 10-watch fixture includes Grand Seiko Snowflake. The Wishlist-cap journey uses Panerai Luminor, which is outside that fixture, to prove no watch was added. Before tapping a Profile Wishlist tile, scroll it clear of the floating tab bar.

The primary paywall reserves its trial-timeline space when Monthly or Lifetime is selected. Trial text remains visible and accessible only for Annual, while plan cards and the sticky CTA stay in place.

`leaderboard-row-*` identifiers are stage markers too. Select the collector button by handle within the leaderboard ScrollView rather than treating the marker as a Button.

After a purchase, a delayed server entitlement keeps the authorized price lookup pending during its bounded polling window; 403 access checks retry without pricing work, while 401 stops immediately.


Gallery verification: confirm brand and model share one Inter title with equal size, weight and color across scan, detail and grids. Feed headers and everyday screen titles use Inter. Instrument Serif is limited to the Collection total and paywall headlines/offer. Confirm headings, watch captions and the `All` chart control use natural case without uppercase transformations. Inspect the shared hierarchy across core tabs, watch detail, scan, confirmation, Saved and primary paywall in Light/Dark. Scan rationale is inside `scan-result-details`; history is inside `scan-result-history`. The contextual paywall exposes `paywall-scan-watch`. `testScanCasebackAtLargeText` checks the identity and paywall with accessibility text. Confirm the sticky action remains reachable, facts stack, models wrap and the watch remains whole. Also inspect the paywall on an available smaller iPhone. See decision 0098.


Shared button verification (decision 0100): inspect full-width 52 pt / 16 pt geometry, neutral secondary fills in Light and Dark, compact capsules and large-text wrapping in the core/scan journeys. `testScanPricePurchaseContinuesToEstimate` uses `-UITestPurchaseDelay` with `StubPurchaseService` only to capture `paywall-purchase-loading`, assert `Completing purchase…`, disabled interaction, VoiceOver Loading value and unchanged button height, then verify successful paid lookup. Real purchases and synchronous collection saves have no artificial delay. Check `scan-saved-without-valuation-light` / `scan-saved-without-valuation-dark` for the neutral `Scan another` action.


Header cleanup (decision 0101): core captures cover the balance without a small header and Settings cards without generic group headings. Scan/save captures cover identity, pricing, confirmation and Saved without stage eyebrows. The free-price journey captures the paywall without TimeBox membership and the one-line empty Add guide; the accessibility journey checks that the scan identity clears Close and paywall content remains reachable. Keep metric captions and input labels where they explain otherwise ambiguous information.


Scan image gate: `testScanShowsOwnPhotoWhilePictureIsPending` now verifies a disabled Creating image action and no price/confirmation, with Close still working. `testScanImageFinishesBeforeOpeningPricePaywall` uses `slow-artwork` to verify disabled → enabled → price paywall → Find the price with Save to collection beneath it in both appearances. `testScanImageFailureOffersRetryWithoutAdvancing` uses `artwork-failure` for the error, retry and close path. These fixtures require `-UITestMode -UITestScan`. Unit tests cover download completion, failed-download retry and polling-timeout recovery. `scan-image-error` and `scan-image-retry` identify recovery controls; `scan-result-continue` remains the pending/ready primary action.


Photo-centered scan (decision 0103): run `testScanLibraryAdjustmentAndPhotoEvidence` for the front/caseback editor, cancellation preserving the front, inspection photo and evidence magnification in Light/Dark. `-UITestPhotoAdjustment` adds a deterministic imported photo and preview only with `-UITestMode`; production still uses PhotosPicker. Check `scan-adjust-use`, `scan-adjust-cancel`, `scan-adjust-reset`, `scan-adjust-rotate`, `scan-adjust-zoom`, `scan-front-captured`, `scan-identification-status`, `scan-evidence-front`, and `scan-evidence-caseback`. Confirm outside-frame dimming, complete visible artwork, no fake progress and retained image gating. Run `WatchAppTests` for crop export/rotation/bounds and camera positioning geometry. Inspect large-text camera/result screenshots; hardware saliency and motion require a physical device. Legacy `perf-reel.sh` / `testReelDrive` names now measure the quiet inspection wait, not a reel.


Inline scan fact (decision 0104): `testScanAnswersWithModelPictureAndSaves` verifies `scan-result-fun-fact` appears beneath the title without opening a disclosure, in Light and Dark; the paid page retains its About this watch tray. `testScanOfAnUnlistedWatchSavesItsNameAndPrice` verifies a missing fact adds no text. Include `testScanCasebackAtLargeText` to inspect wrapping and the pinned action at accessibility text sizes.


Integrated Add Watch verification (decision 0105): `testCameraFirstSourcesAndGalleryAdjustment` checks the centered shutter above the ordered four-action row, returning from Link/Search, cancel/reopen of the gallery crop editor and transition to required caseback in Light/Dark. `testPastedLinkFindsTheWatch` covers validation and catalog fallback. `testServerModelIsBrowsedSavedAndAddedWithoutAScan` checks server catalog discovery, save/add and missing-history honesty. The three question journeys cover choices, typed markings, a back photo and skipping. Existing scan journeys open directly into the camera before taking paired photos; they retain image readiness and explicit paid pricing checks. `tester-build` distinguishes the installed version/build. Run the local HTTP harness with stand-in AI to cover follow-up responses without estimates, owner isolation, paid access, diagnostics and exact-feature pricing. Migrations 0027–0030 require local reset and pgTAP. Staging schema parity must be checked before any migration push; never use a broad deployment script just to update the scan functions.


For scroll-driven checks, target the Wishlist horizontal scroll view itself rather than a guessed screen coordinate. Before hit-testing a scrolled control, bring its full frame into the viewport; iOS can report an invalid activation point for a partially clipped element. Search helpers use `add-watch-open-search` directly from the camera. Performance scripts acquire the same simulator lock as UI checks. Live `perf-drive.sh` and `perf-idle.sh` also hold the backend lock, acquired before the simulator lock, so resets cannot invalidate a sample. Workflow tests verify that all three performance tools wait before touching a busy resource; they use fake simulator commands and temporary locks, not the real simulator.


Camera-first verification (decision 0106): `testCameraFirstSourcesAndGalleryAdjustment` asserts the framing guide center against the full screen in both axes, shutter center, source order, row alignment, minimum touch sizes and source return paths in Light/Dark. `testCameraDeniedKeepsAlternateSourcesAvailable` uses Debug-only `-UITestCameraDenied` to verify disabled capture and available Photos/manual entry; it does not request or change OS permissions. `testManualConfirmWatchKeepsIdentityEditable` enters directly through `add-watch-manual`. `testScanCasebackAtLargeText` captures the source actions in two columns at the largest text size, with scrollable guidance and reachable capture controls. Inspect the actual camera screenshots on a smaller available iPhone too. The viewfinder uses real camera content on devices; mockup Cartier art does not ship.

Frame-shape verification: `testCameraFirstSourcesAndGalleryAdjustment` taps `add-watch-reticle` square → circle → square, verifies its Square/Circle accessibility value and screen center, and checks that the circle persists through Link/Search returns and into caseback. Inspect `camera-first-circle-light` and `camera-first-circle-dark` for a matching circular shade cutout. Photos stay rectangular.


Guided Add by hand verification (decision 0107): `testManualConfirmWatchKeepsIdentityEditable` covers blank-form gating, a custom name, revising identity, keep-editing on close, and saving without a value in Light/Dark. `testManualSuggestionsPreserveOwnershipAndExactValue` covers explicit suggestions, reference fill, editing away from a match, retained ownership fields and an exact cents valuation with condition/extras. `testManualEntryAtLargeTextAndDiscard` checks long names, reachable pinned actions, stacked conditions and discard at accessibility XXXL. `testManualPhotoAndInvalidAmount` uses the existing Debug-only `-UITestPhotoAdjustment` fixture to exercise personal photo add/remove/re-add and rejects excess decimal places. Real PhotosPicker selection remains a device check. Selectors: `manual-continue`, `manual-add-reference`, `manual-brand-<name>`, `manual-suggestion-<id>`, `manual-edit-identity`, `manual-add-value`, `manual-photo`, `manual-photo-remove`, `manual-keep-editing`, `manual-discard`. `ManualWatchEntryTests` covers blank names, matching constraints, selection invalidation, no sample price/history inheritance, and bounded amounts. Inspect entry, suggestions, ownership, photo, saved and large-text captures; existing matched confirmation and camera-denied journeys remain regressions.

After a manual save, `Add another by hand` opens a clean manual draft directly, retaining the watch already saved. Photo scans keep `Scan another`. The photo/amount manual journey also verifies this repeat-add path.


Scan atelier verification (0108): `ScanExperienceViews.swift` maps to confirmation, scan and onboarding journeys, including `testScanPriceSearchCompletesBeforeOwnership` for the six native screens in Light/Dark. Inspect the paired real photos, inline story, entire watch silhouette, separate price search with no invented amounts, settled result, ownership and private/unknown-aware Saved. The pending-price journey exercises cancel/back/retry and unpriced persistence. Keep the paid/free, artwork readiness, no-estimate, large-text and manual ownership checks. `WatchAppTests` verifies late-answer cancellation/retry and exact-model stories; server tests validate same-call facts and identity changes. Check an available smaller iPhone; Reduce Motion suppresses decorative sweeps and spatial watch travel. No production waiting timer is introduced.

`testScanPriceJourneyAtLargeText` also checks stacked Box/Papers controls, scrolls to the complete price and saved total, and captures the status-bar boundary. The normal six-screen journey asserts clearance between About this watch and Continue on the smaller phone.

### Scan motion, facts and deadlines (0109)

Run `testScanWaitingHeadersRotateDuringRealMotion` with its built-in `-UITestRealTime` fixture; verify both header values change and retain the ellipsis while the photos/cards move. Record and inspect the native motion, not only screenshots. Run `testScanPriceAccessFailureOpensPaywall`, the six-step price journey and its large-text variant. All price fixtures, including `price-access`, need the local paid-plan setup; that fixture never bypasses the live server entitlement. Unit tests cover the 25-second request-inclusive deadline, short 403 grace period, cancellation and T80 compatibility fact. Backend changes require `_shared/watch_facts.test.ts`, migration 0031's pgTAP tests and HTTP tests proving an unlisted model generates and then reuses its cached fact.


Price-access recovery (0110): `testScanPriceAccessFailureOpensPaywall` starts with local paid access and a rejected server lookup, then verifies the contextual paywall, close revealing `scan-result-save` below the retained `scan-result-continue`, explicit reopening without retrying rejected access, and an unvalued save through ownership in Light/Dark. `testScanPricePurchaseWithDelayedAccessDoesNotReopenPaywall` verifies a completed purchase keeps the access explanation and retry/continue actions when server verification is delayed. Run these with the existing Free-dismissal, purchase-success and subscriber-pricing journeys plus `WatchAppTests`. Inspect `scan-price-access-paywall-*`, `scan-price-access-dismissed-*` and `scan-price-purchase-awaiting-access`. A cached paid flag is not a paywall purchase outcome.
