# TimeBox: agent guide

## App

For watch collectors, TimeBox turns a photo of a watch into its model, value over time, and a collection portfolio in seconds. The official product name is TimeBox. The App Store listing name is TimeBox: Collection Tracker. The home-screen display name is TimeBox. Internal Swift module, Xcode targets, schemes, and bundle IDs stay `WatchApp` / `WatchAppTests` / `WatchAppUITests`.

UX references: Copilot Money (portfolio charts), Depop / Airbnb (swipeable cards), Cal AI / PictureThis (camera to fast result). Domain watch-outs: market pricing now caches condition-agnostic values in `watch_price_daily`; a licensed sold-comp API should still replace the web-grounded provider before treating the numbers as production-grade. Collection-value privacy, App Store report/block for user content, Sign in with Apple if Google sign-in is offered.

Annual: $119.88/year, shown as $9.99/mo with "Billed $119.88/year" and a Save 50% anchor against Monthly. Monthly: $19.99/mo, billed monthly. A 35%-off first-year rescue offer on Annual is $77.88/year ($6.49/mo). `PricingCatalog` is the integer-cent source of truth for those amounts. Free holds 3 watches; Monthly and Annual have no limit. Free trial length is still an open product decision. Track install-to-trial, trial-to-paid, and activation (logged 2+ watches).

## Stack (nothing else)

- Backend: Supabase (Postgres + Auth + Storage + Edge Functions). This overrides the playbook Cloudflare default. See `docs/decisions/0001-supabase-backend.md`.
- Data access: thin service boundaries (`SupabaseService` on iOS; Edge Functions on the server). No ORM. Schema lives in `supabase/migrations/*.sql`.
- Auth: Supabase Auth. Anonymous use first where the product allows it, then Sign in with Apple, Google, and email. Account deletion must delete server data.
- Storage: Supabase Storage buckets `watch-photos` and `avatars`. Validate upload size and type.
- AI: DeepSeek via OpenRouter by default, OpenAI as fallback. Calls only from Edge Functions. Timeout, fallback model, per-user quotas, validate model output, log cost.
- Payments: Superwall on mobile. `entitlements` is the server source of truth, written only by verified webhooks. The app reads its own entitlement row.
- Analytics: `events` table (`snake_case` names). Every user-visible feature emits an event.
- iOS: SwiftUI (`apps/ios`). The Xcode project is generated from `apps/ios/project.yml`. See `docs/decisions/0002-xcode-project-structure.md`. Android (React Native) is parked in `docs/later.md`.

## Commands

| Do | Run |
|---|---|
| Copy env template | `cp .env.example .env` |
| Start local Supabase | `supabase start` |
| Stop local Supabase | `supabase stop` |
| New migration | `supabase migration new <name>` |
| Reset local DB (applies migrations) | `supabase db reset` |
| Push migrations (staging) | `supabase db push --remote=<staging ref>` |
| Serve Edge Functions | `supabase functions serve` |
| Postgres RLS + RPC tests | `./supabase/scripts/verify-db.sh` |
| Edge Function unit tests | `(cd supabase/functions && deno check */index.ts _shared/*.ts && deno test --allow-env _shared/*.test.ts)` |
| Edge Function live HTTP tests | `./supabase/scripts/verify-functions.sh` |
| Regenerate Xcode project | `apps/ios/scripts/generate-project.sh` |
| Open iOS app | `./apps/ios/scripts/generate-project.sh` then `open apps/ios/WatchApp.xcodeproj` |
| Unit + schema contract tests | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only WatchAppTests` |
| Rerun one failed journey | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only <testName> --keep` |
| UI verification (affected journeys + unit tests) | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh` |
| Preview the selection | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --list` |
| Share poster mockups, 1-15 watches | `.cursor/skills/verify-watch-app/scripts/share-mockups.sh` (`--studio` adds share-screen shots) |
| Open the app with N watches | `.cursor/skills/verify-watch-app/scripts/share-mockups.sh --open 9` |
| UI verification for a committed branch | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --base main` |

Pick a simulator UDID from `xcrun simctl list devices available`. Do not assume a device name exists on every Mac or GitHub runner.

Humans only: production deploys, production data changes, App Store submission.

## Living Documentation

Every PR that changes architecture, data models, folder layout, verification scripts, product behavior, or visual identity MUST update these in the same PR before merge:

- `DESIGN.md`
- `AGENTS.md`
- `CLAUDE.md`
- `docs/brief.md`
- `docs/decisions/`
- `.cursor/skills/`

If a change makes any of those files wrong, the PR is not done.

## Rules

1. Run the relevant checks before done. iOS: `WatchAppTests` (including `SchemaContractTests`) and, for UI changes, `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh`. That script runs only the journeys the diff can affect. Do not widen a page-specific change to `--all`; use `--all` only when the user asks or before a release. Read screenshots only for the screens it selects. When you add a screen or a journey, update `SCREENS` in `affected-tests.py`. SQL: apply migrations on a local Supabase (`supabase db reset`). GitHub Actions runs `WatchAppTests` on Mac Catalyst for every pull request and on the iPhone simulator for pushes to `main` (`.github/workflows/ios-ci.yml`).
2. Ask before adding dependencies or vendors. Do not introduce a second backend, a second auth provider stack, or an ORM.
3. Keep database, auth, and storage calls behind thin service boundaries so a future backend migration stays localized.
4. AI keys never ship in the iOS app. Stream or return identification results from the server. Log every AI call (`ai_call`) with cost.
5. Follow `DESIGN.md` for visual identity, motion, and UI critique. Use existing design tokens and components in `apps/ios/WatchApp/DesignSystem/`. Additive SwiftUI craft lives in `.cursor/skills/swiftui-design-craft/SKILL.md` and is subordinate to `DESIGN.md`.
6. Every user-visible feature emits an event.
7. Schema changes are SQL migrations, staging first. Enable RLS and write explicit policies and GRANTs for every new `public` table. Update Swift `CodingKeys` and `SchemaContractTests` in the same PR.
8. Never touch production data, deploy to production, or commit secrets. Never put the service role key in a client.
9. Decisions go in `docs/decisions/NNNN-title.md`. Park non-MVP work in `docs/later.md`.
10. Entitlements are written only by verified Superwall / App Store webhooks.
11. Treat `apps/ios/project.yml` as the source of truth for the Xcode project. Never hand-edit `project.pbxproj`. After adding sources or changing targets, run `apps/ios/scripts/generate-project.sh` and commit the generated project.
12. Follow the Living Documentation rule above.

## Schema contract

`apps/ios/WatchAppTests/SchemaContractTests.swift` reads all ordered `supabase/migrations/*.sql` files from disk (`CREATE TABLE` and `ALTER TABLE`) and checks Swift `CodingKeys` and enum raw values against Postgres columns and `CHECK (... IN (...))` constraints.

Backend tables now cover `profiles` (including `handle` and `country_code`), `user_settings`, `watch_catalog`, `catalog_price_history`, `watch_references`, `watch_price_comps`, `watch_price_daily`, `watch_online_prices`, `ebay_version_prices`, `watches` (including `currency_code`, `artwork_style`, `catalog_id`), `watch_valuations`, `wishlist_items` (including `currency_code`, `rank`, `artwork_style`, `catalog_id`), `wear_logs`, `entitlements`, `invites`, `friendships`, `feed_posts` (including `watch_name`, `artwork_style`, `photo_path`, `rating_tenths`, `like_count`, `comment_count`), `feed_post_likes`, `feed_comments`, `feed_comment_likes`, `follows`, `notifications`, `message_threads`, `direct_messages`, `message_reactions`, `content_reports`, `user_blocks`, `events`, `ai_calls`, and `webhook_events`. See `docs/backend.md`, `docs/decisions/0059-supabase-backend-infrastructure.md`, and `docs/decisions/0064-market-pricing.md`. A scan of an unlisted watch gets a private picture, and `watch-price` looks online for any scan without a price; see `docs/decisions/0066-unlisted-watches-and-online-prices.md` and `docs/decisions/0067-ai-spending-cap.md` (one daily cap on AI spending). A name that enough sellers use joins `watch_models` by itself; see `docs/decisions/0068-new-watches-join-the-list.md`.

Intentional client-only fields, documented in `SchemaContractTests`:

- `FeedPost` projected/view fields: `author_display_name`, `author_handle`, `liked_by_me` (projected by `get_feed` RPC)
- `Referral.invitee_display_name` and `BlockedUser.display_name` / `BlockedUser.handle`
- `UserProfile` is a computed Profile-tab snapshot, not a table

Money stays integer cents in Swift (`costCents`, `estimatedValueCents`, and so on). Postgres stores those amounts as `numeric(12, 2)` dollars on `cost`, `estimated_value`, `estimated_price`, `preferred_price_min`, `preferred_price_max`, and `estimated_market_value`. CodingKeys use the SQL column names. `MoneyConverter` provides base-10 `Decimal` conversion for live `SupabaseHTTPClient` sync.

## Done means

Works in the running iOS app (or local Supabase for schema-only work), migrations apply cleanly, RLS policies match the access model, events fire for user-visible features, `WatchAppTests` pass, living docs match the change, and the PR says how you verified.

## Local-first iOS (current)

The shipping iOS client uses `LocalWatchAppService` and a JSON `LocalStore` behind the `SupabaseService` protocol. Collection, Wishlist, Feed, and Profile persist on device. When Supabase is configured, `CloudSync` syncs watches, valuations, Wishlist, profile, and preferences in the background: the UI writes to `LocalStore` first, `LocalStore.sync` holds each row as the server last confirmed it, and conflicts merge by column. `FeedSync` syncs Feed posts, likes, comments, follows, report/block, wrist-shot uploads, and the server invite gate. Wear-log history and messages stay local. See `docs/decisions/0061-offline-first-cloud-sync.md` and `docs/decisions/0063-social-feed-sync-uploads-and-referrals.md`. Social Feed stays locked until three friends join (`inviteGate` / `feed_unlocked_at`). A locked Feed still seeds and shows the sample collector posts: the collector can scroll the first three, then a blurred teaser and a bottom Collector Pass Tray appear. Compose stays locked until unlock. Report and block hide user content immediately. If every author is blocked, Feed shows a quiet empty state with Manage Blocked Users. A corrupt or unreadable `store.json` recovers to a clean default. Free holds 3 owned watches; demo sample watches do not consume that cap. Add Watch and Wishlist Move to Collection open the paywall at the cap and keep the wishlist item. The first owned watch replaces a demo collection. Delete Account wipes the local store and returns to onboarding. `store.json` writes run on a background queue; `flushPendingEvents()` waits for them. See `docs/decisions/0053-faster-navigation-and-store-writes.md`.

Paywall: `PricingCatalog` owns Monthly and Annual cents, `$/mo` equivalents, 50% annual savings, 35%-off rescue cents, and product IDs. `PurchaseCoordinator` buys those products through StoreKit 2 (`TimeBox.storekit` on Simulator), Restore Purchases calls `AppStore.sync()`, and `EntitlementSync` reads `GET /functions/v1/me-entitlements` with the Keychain session. The last server plan stays cached offline. Superwall can wrap `PurchaseServing` later without rewriting the Paywall. See `docs/decisions/0062-storekit-entitlement-sync.md`. The primary paywall pre-selects Annual at `$9.99/mo` billed `$119.88/year`, and shows Monthly at `$19.99/mo` beside it. A `WatchFan` sits on the green stage above the title, a connected trial timeline, and the two plan cards. The Annual `Save 50%` pill stays untruncated. Tapping the top-right `X` (`paywall-close`) drops the paywall away and lands a wrapped gift, once per paywall session. Opening it (`rescue-open`) throws the lid off with confetti, then the lid drops back on above `35% off`, `$77.88/year` beside struck-through `$119.88/year`, `$6.49/mo`, `You save $42`, and `Claim 35% off`. The gift art is `rescue-gift-base` and `rescue-gift-lid`. Rescue claims persist `EntitlementState.offer = .rescue` so Profile shows `Annual plan rescue`. Rescue has no Continue free button; its `X` (`rescue-close`) returns to the 3-watch Free tier.

Design system: `DESIGN.md` is the canonical visual, motion, and UI-critique source of truth. Runtime tokens live in adaptive `AppTheme` and `Assets.xcassets`. Language uses bundled Inter through `AppTheme.Typography.inter(size:weight:relativeTo:)`; prices, references, dates/ratings, and numeric metrics stay on JetBrains Mono. Tab roots keep each `NavigationStack` mounted in a state-driven container under an icon-only `FloatingIconTabBar` with accessibility labels `Collection` / `Wishlist` / `Feed` / `Leaderboard` / `Profile` and identifiers `tab-collection` / `tab-wishlist` / `tab-feed` / `tab-leaderboard` / `tab-profile`. `Haptics` fires on tab switches, button presses, and option selection, and no-ops in tests.

Artwork: 28 transparent collectible PNGs ship. `WatchCatalog.renderedReferences` lists them: 14 iconic watches, plus 14 AI-generated renders of other catalog references. The iconic fourteen ship in `Assets.xcassets` as `watch-<slug>` for Rolex Submariner 124060, Omega Speedmaster Professional, Tudor Black Bay 58, Cartier Santos Medium, Seiko SKX007, Grand Seiko Snowflake, Audemars Piguet Royal Oak 15500ST, Breitling Navitimer B01, Casio G-Shock GA-2100, IWC Portugieser Chronograph, Jaeger-LeCoultre Reverso Classic, Panerai Luminor Marina, Patek Philippe Nautilus 5711/1A, and TAG Heuer Monaco Calibre 11. Each cutout is trimmed to the opaque watch with a 10 px safety margin so the watch occupies about 97% of its image height. `WatchArtworkView` resolves those assets. Style A enamel icons (`icon-*`) and the gift art use original rendering. Watchmaker logos are 512×512 square marks with Light and Dark luminosity variants, shown in a square `BrandLogoView`. The home-screen App Icon is the opaque `1024×1024` RGB PNG `timebox-appicon-1024.png` in `AppIcon.appiconset`: white isometric `TB` cube on `#006039` with Soft Tuck alignment (top plane 91% depth, `B` face 95% depth, recentered watch) and three straight-line cuts on the `B` right edge. The vector master is `docs/brand/timebox-appicon.svg`.

Onboarding follows `OnboardingFlow.steps`: welcome, goal, favorite brand, brand figures, a scan of a watch from that brand and its result, collecting years, collection size, how that size ranks (`OwnershipRank`, survey values plus a curve estimate for 7 to 9 and 11 up), collection worth, price-check frequency, tracked prices, the time those checks take (`PriceCheckTime`, twice a week at 5 minutes each), price alerts, community, ratings (samples, debug builds only until `AppRatings.published` is set), name and username, birthday, a watch from that birth year (`BirthYearFact`), a three-step plan for that goal (`GoalPlan`), personalizing, paywall. Headlines sit at the top of the stage (`OnboardingShowcasePage`), except on Welcome, which keeps its headline and Apple button in a bottom sheet. Every onboarding page is on the green stage, always dark, with white main buttons (`primaryButtonKind`). Custom note tags persist in `CollectorPreferences.customNoteTags`. Answer slides take no input beyond Continue. Every question needs an answer, and the Apple button is the only way in. It is a local stand-in with no entitlement, because personal teams cannot sign one; replace it before release. Copy leads with money: what a watch is worth, when to sell, and when to buy. Never promise a profit. `BrandInsight` holds placeholder brand figures. Onboarding saves no watch, so Collection starts empty and `AppTour` shows how to add one: Add, camera search, Feed, Profile. `tourPending` on `OnboardingState` starts it once. `OnboardingCopy` owns the copy. Answers persist in `OnboardingAnswers` on `OnboardingState`. Price alerts are shown but not built, so the alerts screen must not ship before they are. `SetupChecklist` drives the next-step card on Collection. `TrialReminder` sends one notification two days before a trial converts, and permission is asked only after a trial starts. See `docs/onboarding.md` and `docs/decisions/0056-brand-figures-gift-and-tour.md`.

Pass 4A adds shared primitives in `DesignSystem/Primitives.swift`: `CompactFilterPill` / `PillSelectorRow` (28 pt inverted `#006039` active pills, no stroked outlines), `WatchListRow` (52×52 artwork, single-line Brand + Model, fixed 12 pt mono reference, and non-truncating values). Collection has no `Collection` title: the portfolio value and chart start below the safe area, a compact `Demo` pill sits beside the value on demo collections, a full-width `Add Watch` bar sits under the range pills, and search expands from an icon inline with the sort pills. Collection does not pin a collapsing portfolio header. Chart scrubbing updates value, delta, and date with `Haptics.selection()` and snaps back on release. Collection uses `WatchListRow`. Add Watch opens a headerless brand-segmented catalog with a 2-column line grid, reference drill-in, camera / photo fallback, and `Search watches or ref...`. Cold start uses a `#006039` `UILaunchScreen` plus `SplashOverlay` with the Soft Tuck cube at 168 pt.

Pass 4B adds Feed collector messaging on an in-memory `MessagingServing` / `MockMessagingStore`. Models are `MessageThread`, `DirectMessage`, and `MessageWatchContext`. Four seeded threads cover Maya Chen / Rolex Submariner 124060, Julian Park / Omega Speedmaster Professional, Elena Rossi / Tudor Black Bay 58, and Noah Alvarez / Cartier Santos Medium. `openOrCreateThread(for:watchContext:)` reuses a collector thread and attaches the watch card. Opening a thread clears `unreadCount`. Sending appends immediately, fires `Haptics.lightImpact()`, and stays in session memory. Feed shows `feed-messages` on the header whether the invite gate is locked or unlocked. Each collector post has `feed-message-<handle>`. Inbox is `MessagesInboxView`; the 1:1 thread is `MessageThreadView` with `WatchContextCard` and `MessageComposerBar`. `MessageThreadView` keeps `message-thread` on a containing accessibility element so `message-watch-context` stays visible to XCTest.

Pass 4C scales `LaunchLogo` to 168 / 336 / 504 px so `UILaunchScreen` matches the 168 pt `SplashOverlay` cube. Demo collections stay sample data: they do not consume the Free 3-watch cap, `Add Watch` opens the catalog, and the first owned watch or Wishlist move replaces the demo pieces. Three owned watches still open the Free paywall.

Pass 4D centers `SplashOverlay`'s `LaunchLogo` on the full screen, matching `UILaunchScreen`.

Flat emerald capsules are the primary CTA style. `AppTheme.FlatButton` owns the pressed fill, press scale, and disabled opacity. `FlatButtonStyle`, `FlatButtonFill`, and `FlatButtonLabel` in `Components.swift` drive `PrimaryButton`, `CompactHeaderPillButton`, `CircularIconButton`, `CloseIconButton`, and `TextLinkButton`. Collection `Log Wear` sits in `LogWearCard`, a white borderless card under the timeframe rail with the last worn watch, `What are you wearing?`, and a flat emerald `Log Wear` pill. The whole card is one button. Option 2 Hairline Ghost is the canonical secondary button style: `AppTheme.HairlineGhost` owns the near-transparent fill, 1 pt ink stroke, 12 pt radius, Inter Medium labels, and quiet opacity press. `HairlineGhostButtonStyle`, `HairlineGhostFill`, and `HairlineGhostLabel` drive `SecondaryButton`, Feed `Message`, and other utility buttons. Destructive tertiary actions use `TertiaryDestructiveButton`. `FloatingIconTabBar` is a neutral charcoal/obsidian capsule with a muted selected pill and no emerald fill or glow. Icon-plus-label pairs center as one unit with a bare glyph and no circular well; text-only labels stay centered; icon-only glyphs use `ButtonGlyph.opticalOffset(for:)`. Compact pills keep a 44 pt hit target.

Collection uses a Robinhood-style full-bleed portfolio chart: hero balance, a single delta line, no grid or axis labels, adaptive `#006039` / emerald stroke (red when the selected range is down), drag-to-scrub with `Haptics.selection()`, and compact `1M` `3M` `6M` `1Y` `ALL` pills. Collection and Profile scroll content keep `AppTheme.Layout.tabBarClearance` above `FloatingIconTabBar`. Profile starts on the avatar, name, and handle with no `Your Profile` title. The plan label (`profile-membership-copy`) and Upgrade pill (`profile-upgrade`) lead Settings. Mock Apple / Google continue rows keep leading marks, and Collection / Preferences / Account stay icon-led. Edit Profile presents from a single `ProfilePresentedSheet` route. Tester controls keep identifiers on each button. Watch rows use `WatchNameFormatting.displayTitle` so Brand + Model stay on one line. Feed Compose keeps `Publish` (`feed-compose-publish`) in a bottom inset that stays above the keyboard.

Pass 5A removes the circular well around `plus` on every Add button, restyles inputs as white surfaces with a soft shadow, strips redundant chrome titles (`Your first watch`, `Watch`, `Value over time`, `Your Profile`), deletes wear-log UI while keeping `wearLogs` Codable decoding, makes matched Confirm Watch identity and value read-only, scales transparent watch artwork, and centralizes `snappy` / `morph` / `reveal` springs on `AppTheme.Motion`.

Pass 5B adds a persisted `CollectionViewMode` switcher (`list`, `twoColumn`, `threeColumn`) on the Collection watch-list header, equal-height two- and three-column watch cards, an `Add Watch` bar with a bare `plus` and a restrained shimmer, and `Share your collection` under that bar. Sharing opens `CustomPopupOverlay` with `CollectionShareCardView`, a hide-values toggle, and a `@3x` `CollectionShareRenderer` PNG handed to `ShareLink`. Empty collections hide the share action. The Collection header now uses one bare view-mode icon that cycles those three layouts, keeps sort pills unclipped, and sits the portfolio value below the top safe area.

Pass 5C replaces every in-app `.sheet` and `.fullScreenCover` with `CustomPopupOverlay` compact or full cards. Add Watch opens camera-first as Option 3 Minimalist Halide HUD: full-bleed preview, bare close and flash, `Align watch dial` reticle, white shutter, and one Search glyph. Search has a top-right `plus` for manual entry. The Wishlist All tab groups watches by brand. Identifying leads to Result Reveal, then Confirm Watch. Messaging is collector-to-collector, with conversation starters, tap-to-react emoji, and neutral Message buttons. `watch_context` still decodes on older payloads.

Locked Feed previews the first three seeded collector posts, then slides up a bottom Collector Pass Tray after the collector scrolls past post 3. The tray titles `Unlock the Feed`, arranges Friend 2 / Friend 1 / Friend 3 as a pyramid with Friend 1 elevated, and keeps a close `×`. A hidden Feed tab never presents that tray and never hides `FloatingIconTabBar`. Message threads keep outgoing bubbles on the trailing edge and tighten turn and timestamp spacing.

`BuildingCollectionView` is a full-screen green stage: a wave of dots reads the photo inside a bracketed frame while a reel of catalog watches spins past, then stops on the match. It takes about 3 seconds before a short hold on `Found it`. `WatchScanResultView` rolls the price up over a labeled watch, then the watch lifts and a sheet rises with the value, trend, usual range, and three facts above Continue. The usual range is a placeholder 8% either side. Confirm Watch follows, with a large purchase price (`PriceEntry`) and note chips. An empty Collection keeps its full page and points at one `Add your first watch` row (`EmptyCollectionGuide`). See `docs/decisions/0057-onboarding-polish-and-empty-collection.md`. A scan's price reads `Estimated from similar watches` until the collector types a reference through the optional `Know the reference?`, which swaps in that version's price. The app never shows a version it guessed, and no photo goes to eBay. See `docs/decisions/0072-one-reader-and-a-hidden-version-guess.md`. Every `ScrollView` and `List` hides visible scroll indicators.

Physical-device polish tightens the primary paywall, the reminders pop-up, and Share your collection. Compact `CustomPopupOverlay` cards hug their content. Icon-plus-label buttons render a bare glyph with no circular well. The paywall pins `Start 7-day free trial` above an 11 pt footer, fans five watches above a goal-based title, and lists a dated trial timeline. The share card uses a clean TimeBox / value / count header, generously scaled watches, and no stray `Collection` footer.

Collection uses one bare view-mode icon that cycles list, two-column, and three-column layouts. Sort pills keep `Value`, `Gain/Loss`, and `Recently Added` fully visible, selected pill glow hugs the capsule, and tab roots keep content below the status bar and Dynamic Island. Every labeled button shows a bare icon with no circular well. Hidden tabs stay mounted, but only the active tab may present the Feed invite overlay or hide `FloatingIconTabBar`.

Wishlist is an always-alive discovery screen. `WishlistDiscovery` builds `For you` as 10 unique catalog watches, prioritizing the onboarding favorite brand, then iconic collector pieces. Horizontal Matte Chalk tabs cover `Saved (N)`, `For you`, `All` grouped by brand, and each catalog brand. The 2-column grid uses portrait-square studio tiles (~1:1.08) with watch PNGs filling about 94–96% of the tile height and floating captions; the 22 pt heart saves or removes a watch. Tapping a Wishlist card opens `WishlistDetailView`, built on the same `WatchDetailPage` as Collection Watch Detail, with target price, notes, a pinned save button, and Move to Collection. Only the heart saves or removes. The save toast sits 12 pt above the tab bar with `Set target`; the removal toast offers `Undo`. See `docs/decisions/0046-wishlist-detail-page.md`.

UI audit polish keeps Annual selected with a quiet Monthly `$19.99/mo` anchor, quiet Watch Detail metadata, left-aligned Wishlist cards, editorial Feed watch framing, and a compact Edit Profile pop-up. Container accessibility identifiers live on 1×1 `AccessibilityStageMarker` siblings so iOS 26 cannot overwrite child identifiers.

Simulator polish keeps Collection sort pills in a clipped leading strip beside sibling Search and view-mode icons, drops the Feed subtitle under the `Feed` header, renders Watch Detail back as a bare chevron, and wraps Wishlist card titles onto two lines with no ellipsis.

Editorial UI polish restyles Collection and Wishlist grids as studio tiles with floating captions, switches Collection timeframes and sort to Editorial Rail, switches Wishlist tabs to Matte Chalk, compacts Feed Message, and opens Share Collection as a full-screen poster capped at 12 watches with backdrop, reorder, and hide-values editing. Share Collection now floats a studio-lit, content-height Story Poster on pure black, with a tight overlapped hero cluster and hairline-ruled rows.

Typography is Inter for headings, titles, labels, captions, buttons, and Feed text, with JetBrains Mono reserved for prices, references, and numeric metrics. Bundled cuts live in `apps/ios/WatchApp/Resources/Fonts/` and register in `UIAppFonts`.

Hairline Ghost is the canonical secondary button style. Two-column Collection and Wishlist cards use a portrait-square studio tile with 3 pt vertical and 8 pt horizontal padding so the trimmed watch PNG fills about 94–96% of the tile height.

Add Watch camera uses Option 3 Minimalist Halide HUD: full-screen preview, white shutter, and one 24 pt Search glyph, with no mode rail or watch preview. The Search header has a back chevron and a top-right `plus` for manual entry.

Cold start spins the `LaunchLogo` cube, bursts it open into 14 scattered `splash-<slug>` watches, springs past full spread, snaps everything back in, and rests on the logo for 1.5 seconds (about 4.5 seconds total); Reduce Motion keeps a plain fade.

Watch Detail sets the watch on a deep green stage. A sheet below it, scrolling with the watch, holds the name, maker logo, price, gain, a full-width scrubbable chart, a timeframe rail, and plain detail rows. Dragging the chart swaps the price and gain for that point's price and date. Bare pencil and trash icons sit top-right. The `Cost basis` row opens `CostBasisTray`.

Collection `Log Wear` opens a full-screen 3-slide flow: pick a watch, add an optional wrist shot, then add an optional description and check `Post to Feed` (off by default, allowed while the Feed is locked). The post carries the wear's photo and description, and later edits update it. After a wear today, `LogWearTodayCard` replaces the prompt with the photo, note, and a rotating emoji. Watch Detail counts wears in a `Wears` row under `Condition`, one per watch per day. Editorial Rail sort tabs lead the watch-list header row; a bare `plus` that opens Add Watch, the cycling view-mode icon, and a bare `Share` icon sit at the trailing edge. See `docs/decisions/0045-log-wear.md`.

Feed posts open `PostDetailView`: the post, its comments, and a composer with `@username` suggestions. Comment threads are one level deep, and mentions link to `CollectorProfileView`, which never shows prices. The Feed has `For you` and `Following` sections (`FeedSection`). The Leaderboard tab (`globe`, between Feed and Profile) opens `LeaderboardView`, which shows your rank in the U.S. and ranks collectors by public collection value, each with their handle and watch count. A bell in the Feed header (`feed-notifications`) opens `NotificationsView`. `SocialRouter` owns navigation and pop-ups for posts, comments, and collectors in both Feed and Profile. A locked Feed ends at a fixed-height teaser, and `FeedGateWall` opens the Collector Pass Tray 48 pt from that end. Debug builds add `Test: simulate a friend joining` to the tray. See `docs/decisions/0047-feed-comments-profiles-notifications.md`. A double tap on a post photo likes it. Compose is full screen with three sources (gallery, wrist shot, or a Collection or Wishlist watch), errors under their fields, and an optional star rating. See `docs/decisions/0048-compose-sources-and-double-tap-like.md`.

The Profile tab shows your identity, collection value, neutral tiles (U.S. rank and posts over followers and following, beside `Today` with the watch worn today or `Log a wrist check`), and `Edit Profile`, then Editorial Rail `Collection`, `Wishlist`, and `Posts`. A bare `gearshape` icon (`profile-settings`) opens `SettingsView`, which holds the plan and Upgrade pill, account, sign-in, preferences, Delete Account, and tester controls. Your own posts offer `Edit Post` and `Delete Post`. `CollectorProfileView` has a `Follow` button, and follow counts open `FollowListView`. Its watch tiles open `CollectorWatchView`, where the heart saves the watch to your own Wishlist. Watch prices show only on your own Profile tab. Your collection total sits beside your name and is public by default. `Show collection value` in Edit Profile hides it from others. Edit Watch, Edit Profile, and Move to Collection share `EditTray`: a bottom tray with label-in-box fields, chips for condition, box, and papers, and a pinned `Save` above the keyboard. Edit Profile adds, changes, or removes your profile picture, which `CollectorAvatar` shows wherever you appear. See `docs/decisions/0052-own-posts-follows-and-profile.md`.

Do not write test counts in docs. Every branch that adds a test would edit the same line and conflict.

Collector Pass Tray is the locked Feed invite gate: a bottom-anchored custom tray with a pyramid of three friend slots, a split invite-code row, a white Share invite CTA, and a muted redeem action.

