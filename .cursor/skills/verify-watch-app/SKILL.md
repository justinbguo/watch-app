---
name: verify-watch-app
description: Drive the WatchApp iOS app (SwiftUI, apps/ios) in the iPhone simulator through its XCUITest target, capture screenshots as proof, and clean up. Use when you change any screen under apps/ios/WatchApp/Features or the tab shell, or when asked to prove the app still works end to end.
---

# Verify WatchApp (iOS)

The app runs on `LocalWatchAppService`, so no backend or API keys are needed. `-UITestMode` turns `CloudSync` and `FeedSync` off. To test sync against a local stack, set `TEST_RUNNER_SUPABASE_TEST_URL` and `TEST_RUNNER_SUPABASE_TEST_KEY`, then run `WatchAppTests/CloudSyncTests`; `testLiveSupabaseRoundTrip` skips without them. The UI test target `WatchAppUITests` launches the real app, walks onboarding or the main tabs, and attaches screenshots. Feature maps live in `features/`. The home-screen App Icon is `timebox-appicon-1024.png` in `AppIcon.appiconset`; UI journeys do not capture the SpringBoard icon. Cold start uses `LaunchBackground` `#006039` and `LaunchLogo` (`@1x` 168 px, `@2x` 336 px, `@3x` 504 px) so the launch cube matches the 168 pt `SplashOverlay`, both centered on the full screen; `-UITestMode` skips the SwiftUI splash overlay, so record the simulator on a normal launch to check the spin, burst, pause, and return.

The Xcode project is generated from `apps/ios/project.yml`. If a new Swift file is missing from the build, run `apps/ios/scripts/generate-project.sh` and retry. Do not hand-edit `project.pbxproj`.

Unit tests, including `SchemaContractTests`, `FeedProfileServiceTests`, `FeedSocialTests`, `FeedSyncTests`, `FeedMediaTests`, `LocalStoreResilienceTests`, `WatchArtworkAssetTests`, `OnboardingFlowTests`, `CatalogBrandMappingTests`, `PricingCatalogTests`, `ProfilePreferencesTests`, `FlatButtonTests`, `BrushedSteelButtonTests`, `HairlineGhostButtonTests`, `StudioWatchTileProportionTests`, `WatchNameFormattingTests`, `WishlistWatchTests`, `WishlistDiscoveryTests`, `WatchCatalogTests`, `ConfirmWatchPresentationTests`, `MessagingStoreTests`, `LiveMessagingStoreTests`, `CollectionViewModeTests`, `CollectionShareRendererTests`, `WatchScanFlowTests`, demo-cap coverage in `CollectionWishlistServiceTests`, chart formatting coverage in `PortfolioAggregatorTests`, Feed preview-gate coverage in `FeedProfileServiceTests`, market-pricing fallback coverage in `MarketPricingTests`, paywall / reminder copy coverage in `PricingCatalogTests`, and StoreKit purchase / entitlement refresh coverage in `PurchaseCoordinatorTests`, live in `WatchAppTests`. GitHub Actions runs `WatchAppTests` on every pull request (`.github/workflows/ios-ci.yml`). This skill covers UI verification.

## Scope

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
- `-UITestScan <name>` scripts the photo scan with no server. Names: `sure`, `pending`, `no-estimate`, `pricing`, `choose`, `doubt`, `caseback`, `unlisted`, `unknown`, `glare`, `blur`, `offline`, `daily-limit`. It needs `-UITestMode`. The shutter then sends a drawn photo through the real crop and checks. Without it, the shutter picks a sample Submariner. Debug builds only.
- `-UITestServerWatches` lists two sample server models: `timex-t80` with a picture and a price, and `timex-marlin` with neither. It needs `-UITestMode`.
- `-UITestFreePlan` keeps those seeded watches on the Free plan. Use it to start at or near the 10-watch cap.
- `-UITestMessagingSendFails` makes mock sends land as failed so the thread can show `Couldn't send. Tap to retry.` It needs `-UITestMode`.

Tab and Feed tests pass both arguments. The onboarding tests pass only `-UITestMode`.

Run the helper (see Helpers). It needs full permissions. The sandbox blocks CoreSimulator.

## Doctor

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
- Add Watch: camera-first Halide HUD `add-watch-camera-stage`, caption `Align watch dial`, `add-watch-shutter`, `add-watch-open-search`, `add-watch-torch`, `add-watch-close`. Search: `add-watch-search`, `add-watch-search-back`, `enter-manually` (top-right `plus`), and no `add-watch-close`.
- Log Wear: `log-wear-popup`, `log-wear-title`, `log-wear-watch-<brand>`, `log-wear-next`, `log-wear-back`, `log-wear-shutter`, `log-wear-photo-pick`, `log-wear-photo-preview`, `log-wear-retake`, `log-wear-note`, `log-wear-post` (value `Checked` / `Not checked`, disabled once posted), `log-wear-save`, `log-wear-close`.
- Paywall: `paywall-title`, `paywall-timeline`, `paywall-annual`, `paywall-monthly`, `paywall-start-trial`, `paywall-close`, `paywall-limit-context`, `paywall-restore`, `paywall-terms`, `paywall-privacy`. Primary prices read `$4.16/mo` / `Billed $49.99/year`, `$9.99/mo` / `Billed monthly`, and Lifetime `$149.99`. Annual shows a `Save 58%` pill and stays selected above the quiet Monthly anchor. All three plan cards stay hittable above the sticky trial CTA without scrolling. The trial CTA sits above compact footer copy. A failed purchase shows `paywall-purchase-error` in that footer slot. Dismiss with the bare top-right `xmark` (`paywall-close`).
- Rescue paywall: starts wrapped with `rescue-wrapped-title`, `rescue-gift`, and `rescue-open`. After opening: `rescue-title`, `rescue-save-badge`, `rescue-annual`, `rescue-annual-monthly`, `rescue-claim`. `rescue-close` works in both states and continues free.
- Note tags on Confirm Watch: `note-<name>` (marketplaces and custom tags too), `note-new`, `note-new-field`, `note-new-add`.
- Onboarding: `hook-apple` (UI tests get a stand-in that shares the name "Sam Lee"), `hook-get-started` (only when already signed in), `onboarding-back`, `scan-start`, `scan-result-continue`, `years-<case>`, `size-box` (drag), `size-save`, `size-insight-percent`, `size-insight-continue`, `brand-<name>`, `brand-insight-title`, `brand-insight-continue`, `worth-<catalogID>`, `worth-total`, `worth-continue`, `alerts-buy`, `alerts-sell`, `alerts-deal`, `alerts-continue`, `frequency-<case>`, `tracked-dial` (drag), `tracked-save`, `price-time-amount`, `price-time-continue` (skipped at 0 prices), `community-like`, `community-continue`, `ratings-continue`, `name-field`, `username-field`, `name-save`, `birthday-save` (off until a wheel moves), `birth-year`, `birth-year-continue`, `goal-<case>`, `goal-plan-title`, `goal-plan-continue`, `personalizing-title`, `paywall-close`, then `rescue-close`. Choice and brand rows advance on one tap. After a trial starts: `notification-enable`, `notification-not-now`. Collection shows `collection-setup` and `collection-setup-dismiss`.
- Collection chart: `portfolio-value`, `portfolio-gain-loss`, `portfolio-chart`, ranges `portfolio-range-1M`, `portfolio-range-3M`, `portfolio-range-6M`, `portfolio-range-1Y`, `portfolio-range-ALL`. Default range label is `Past year`. Drag the chart to scrub; the hero value and date update while the finger is down.
- Watch detail: `watch-detail-name` reads a single-line Brand + Model such as `Rolex Submariner`. `watch-detail-value` and `watch-detail-gain` sit under the reference. When prices are locked, the market price blurs beside one quiet lock, the sparkline stays visible, and `watch-detail-cost` stays visible. `watch-valuation-chart` spans the sheet; drag it to swap the price and show `watch-chart-selection` (date) while the finger is down. Timeframes are `watch-range-1M` through `watch-range-ALL`. Box, Papers, and Reference match live in Details. Header icons: `watch-edit`, `watch-delete`. Wear log controls are gone.
- Photo scan: `scan-prompt-title`, `scan-prompt-retake`, `scan-prompt-try-again`, `scan-prompt-use-anyway`, `scan-prompt-search`, `scan-prompt-manual`. A choice between models: `scan-option-<model id>`, `scan-choose-none`, `scan-choose-help`. Questions: `scan-question-title`, `scan-answer-<index>`, `scan-answer-unsure`, `scan-answer-type`, `scan-question-skip`. Typed answer: `scan-typed-field`, `scan-typed-send`, `scan-typed-close`. Back of the watch (`back` fixture): `scan-answer-back-photo`, `scan-back-shutter`, `scan-back-photo-pick`, `scan-back-close`. Caseback: `scan-result-caseback`, `scan-result-reference-status`. Reference: `scan-result-reference`, `scan-reference-note`, `reference-field`, `reference-save`. In the `sure` fixture only 126300 has its own price. Found: `scan-result-name`, `scan-result-fun-fact`, `scan-found-continue` (opens the price), `scan-found-fix`. Price: `scan-price-name`, `scan-result-value` (reads `No estimate yet` without one and `Looking for a price` during a search), `scan-result-sample` (`based on 18 listings`), `scan-result-continue`, `scan-result-details` (opens `scan-result-rationale`, `scan-result-reference`, `price-report-open`, `scan-result-fix`). Confirm Watch for an unlisted scan: `aha-estimate`, `aha-unlisted-note`. Links to the listings behind an online price: `price-sources`. How a price was found: `price-report-open`, `price-report-title`, `price-report-watch`, `price-report-dial`, `price-report-note`, `price-report-server` (debug builds), `price-report-retry`, `price-report-close`. Server name in Settings (debug builds): `tester-server`. Reference tray: `reference-title`, `scan-option-<reference id>`, `reference-field`, `reference-save`, `reference-different`, `reference-close`. A saved watch with no value: `watch-detail-no-value`, and `portfolio-value` reads `No estimate yet` when no watch has one. `eachAppearance(_:_:)` runs a scan in Light and Dark.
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
.cursor/skills/verify-watch-app/scripts/perf-scan.sh <derived data folder> # main-thread load while the scan page waits 9 s for its answer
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
