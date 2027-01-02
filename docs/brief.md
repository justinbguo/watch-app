# TimeBox: Collection Tracker

Owner: Justin Guo · Dec 19, 2026 · Enhanced with the AI App Playbook (blakeandersonw/ai-app-playbook) · Original outline kept; additions marked (Playbook)

## 1. Idea

A useful and fun social experience for watch collecting. Monetize through:

- Initial subscriptions: Annual $49.99/year, shown as $4.16/mo with Save 58% against Monthly
- Monthly: $9.99/mo, billed monthly
- Lifetime: $149.99 once
- 50%-off first-year rescue on Annual: $24.99/year ($2.08/mo)

One-liner (Playbook format): "For watch collectors, TimeBox turns a photo of a watch into its model, value over time and a collection portfolio in seconds." Official product name: TimeBox. App Store listing name: TimeBox: Collection Tracker. Home-screen display name: TimeBox.

Playbook fit check. The playbook scores a niche on 7 criteria and says build only at 25 of 35 or more with no 1s.

## 2. Onboarding

Questions:

- How long have you been collecting?
- How big is your collection?
- What’s your favorite brand?
- How often do you check watch prices?
- How many prices do you usually track?
- What name and username do you want?
- When’s your birthday?
- What matters most right now?

How to sequence it (Playbook onboarding pattern):

- Hook: "Every watch you own, in one place", the TimeBox logo, then a watch that changes every 3 seconds with its value, a mini one-year gain chart, and a reaction from a different collector, then the Apple button.
- A photo scan names the brand and model. A Google image search checks a scan's name only when the first read is unsure or sibling versions differ in value by more than 10%, and the AI picks from the pages it finds (staging only until the privacy policy names Google). A watch that is not on our list gets a private picture, and `scan_watch_memory` remembers each collector's own unlisted picture and last price so a rescan reuses them even after the watch is deleted. The price is estimated from similar watches, and says so, until the collector types the reference. Typing it is optional. The tray offers likely references and reads them from a caseback photo on the phone. A watch with no known price gets an estimate from online listings, with links, or `No estimate yet`. A price more than 30 days old shows its date. Listings in another color are left out when enough match. `How we got this price` shows what we read, where we looked, and which listings counted.
- Onboarding follows `OnboardingFlow.steps`: welcome, goal, favorite brand, brand figures, a scan of a watch from that brand and its result, collecting years, collection size, how that size ranks (`OwnershipRank`, survey values plus a curve estimate for 7 to 9 and 11 up), collection worth, price-check frequency, tracked prices, the time those checks take (`PriceCheckTime`, twice a week at 5 minutes each), price alerts, community, ratings (samples, debug builds only until `AppRatings.published` is set), name and username, birthday, a watch from that birth year (`BirthYearFact`), a three-step plan for that goal (`GoalPlan`), personalizing, paywall. Headlines sit at the top of the stage (`OnboardingShowcasePage`), except on Welcome, which keeps its headline and Apple button in a bottom sheet. Every onboarding page is on the green stage, always dark, with white main buttons (`primaryButtonKind`). Custom note tags persist in `CollectorPreferences.customNoteTags`. Answer slides take no input beyond Continue. Every question needs an answer, and the Apple button is the only way in. It is a local stand-in with no entitlement, because personal teams cannot sign one; replace it before release. Copy leads with money: what a watch is worth, when to sell, and when to buy. Never promise a profit. `BrandInsight` holds placeholder brand figures. Onboarding saves no watch, so Collection starts empty and `AppTour` shows how to add one: Add, camera search, Feed, Profile. `tourPending` on `OnboardingState` starts it once. `OnboardingCopy` owns the copy. Answers persist in `OnboardingAnswers` on `OnboardingState`. Price alerts are shown but not built, so the alerts screen must not ship before they are. `SetupChecklist` drives the next-step card on Collection. `TrialReminder` sends one notification two days before a trial converts, and permission is asked only after a trial starts. See `docs/onboarding.md` and `docs/decisions/0056-brand-figures-gift-and-tour.md`.
- Dismissing the paywall shows a once-per-session 50%-off rescue offer before Free.
- Ask for notification permission only after a trial starts.
- Persist structured answers in `OnboardingAnswers` on the local `OnboardingState`.
- Track every step with an `onboarding_step` event so drop-off is visible.
- Seed watches resolve bundled `watch-<slug>` images from `Assets.xcassets` through `WatchArtworkView`. 28 catalog references have their own image; 14 of them are the iconic set.

## 3. Features

### Feature 1: Collection

**UI**

- See a cumulative chart of portfolio value over time
- Ability to segment by watch and timeframe
- Click into any watch to see the specific watch profile

**Functionality**

- Watch identification
- Take a picture of a watch and add it to the personal collection
- Fill in fields regarding cost, month bought, box/papers, and other personal notes
- Use AI to identify the model of the watch and the price over time
- Manage collection: add, delete, edit watch listings

**How to build it**

- Core loop on day 1 (Playbook): photo, AI identification, confirm model, enter cost and month bought, see value. Fake the AI response until the screens are right.
- Identification returns the top candidates with confidence; the user confirms or searches manually. Manual entry never blocks saving. Saving a scanned watch writes `watch_scan_feedback` with the confirmed fields and client timings.
- Fields: photos, brand, model, reference, cost, month bought, box, papers, condition, personal notes.
- Portfolio chart: Robinhood-style full-bleed header with no `Collection` title. Hero balance in Instrument Serif Regular with tight tracking, a single delta line (`+$X,XXX (+X.X%)` plus range label such as `Past year`), an edge-to-edge line with no grid or axis labels, a subtle gradient under the stroke (`#006039` in Light mode, emerald `#3DDC97` in Dark mode, red when the range is down), a dotted baseline, drag-to-scrub with `Haptics.selection()` ticks, and Editorial Rail timeframes `1M` `3M` `6M` `1Y` `ALL`. Integer-cent math throughout. Demo collections show a quiet charcoal `Demo` pill beside the portfolio value. Demo watches do not count toward the Free 10-watch cap; the first owned watch replaces the sample collection. Values carry no `Sample data` label, so a licensed source must land before release. Do not pin a collapsing portfolio header.
- Collection and Wishlist share `WatchListRow` in list mode: 84×84 borderless artwork, single-line Brand + Model, fixed JetBrains Mono 12 pt reference, and non-truncating value / gain or target price. Watch Detail shows Brand + Model on one line, a bare back chevron with no circular well, no `Watch` navigation title, and no `Value over time` header. The watch sits on a deep green stage; a sheet with the maker logo, value, chart, and details sits below it and scrolls with it. Sort by Value, Gain/Loss, Recent, or Brand on an Editorial Rail. Editorial Rail sort tabs lead the watch-list header row; a bare `plus` that opens Add Watch, the cycling view-mode icon, and a bare `Share` icon sit at the trailing edge. Collection uses one bare view-mode icon that cycles list rows, two-column studio-tile cards, and a three-column watch card grid, persisted with `@AppStorage`. Two-column captions show Brand + Model on one line with tail truncation. Three-column captions may wrap Brand + Model onto two lines. Collection `Log Wear` sits in `LogWearCard`, a white borderless card under the timeframe rail with the last worn watch, `What are you wearing?`, and a flat emerald `Log Wear` pill. The whole card is one button. Collection `Log Wear` opens a full-screen 3-slide flow: pick a watch, add an optional wrist shot, then add an optional description and check `Post to Feed` (off by default, allowed while the Feed is locked). The post carries the wear's photo and description, and later edits update it. After a wear today, `LogWearTodayCard` replaces the prompt with the photo, note, and a rotating emoji. Watch Detail counts wears in a `Wears` row under `Condition`, one per watch per day. Add Watch opens Option 3 Minimalist Halide HUD: a full-bleed camera with a white shutter, `Align watch dial` reticle, and one Search glyph. Search has a top-right `plus` for manual entry. The Wishlist All tab groups watches by brand. Share opens a framed content-height Story Poster on pure black when the collection has at least one watch, capped at 12 featured watches, with studio lighting, hide-values, backdrop themes, a reorder/select editor, and a `@3x` PNG share action. The scan result is one green page with a large watch and its price. Confirm Watch keeps Brand / Model / Reference read-only, does not repeat the estimate, and asks for price paid, condition, extras, origin, tags, and notes.
- Tier caps: Free holds 10 owned watches; Monthly, Annual, and Lifetime have no limit. After the first owned watch, the saved-watch page shows the unblurred collection total, `See my collection` opens the paywall once, then free prices lock. Collection photos and names stay readable; prices blur beside a quiet lock, and the chart stays visible. Watch Detail blurs the market price, keeps the sparkline visible, and leaves cost basis visible. Scrolling tab roots mask the status bar so content stays below the clock. Share Collection hides values for a locked Free plan. Leaderboard blurs every dollar total. Demo sample watches do not consume the Free cap. Adding past the cap opens the paywall with that limit in context. Premium remains a tester-only unlimited plan.
- Watch profile: single-line Brand + Model, mono reference, estimated value and delta, then artwork or photo beside a scrubbable value chart that shows price and date under the finger, then Details rows for cost basis, purchase date, Box, Papers, Reference match, condition, wears, and notes. Bare pencil (edit) and trash (remove) icons sit top-right. Wears persist in `store.json` as `wearLogs` and sync to `public.wear_logs`.
- Price over time reads the WatchCharts-lite cache in `watch_price_daily` when Supabase is configured, and falls back to local catalog estimates offline. The public daily curve stays condition-agnostic. After Confirm Watch, the saved collection value applies documented condition and box & papers multipliers. A licensed sold-comp API can replace the web-grounded provider later without iOS changes.
- States: empty collection keeps the full page and points at one add row; identification failure falls back to search; loading skeletons; error keeps entered data.
- Activation target: logged 2+ watches. After the first watch, prompt "Add another watch".

### Feature 2: Wishlist

**UI**

- Always-alive discovery grid of catalog watches with `For you`, `All`, brand tabs, and a `Saved` tab
- The heart on a card saves or removes a watch. Tapping the card opens a detail page like Collection Watch Detail, with target price, notes, save, and Move to Collection

**Functionality**

- Persist rank order locally. `wishlist_items` has no rank column yet; the client stores `rank` until a migration lands.
- Edit or delete a wishlist item.
- Move to Collection opens a confirmation pop-up prefilled with the target price, box/papers, and purchase date. The move checks the entitlement cap and removes the wishlist item in the same local write. The new watch keeps the catalog market value as its estimate, not the target price.
- Later: recommendation feed, ratings, share to Feed, and price-drop alerts (parked until a permitted data source exists).

**How to build it**

- Wishlist never shows a barren empty state. The default tab is `For you` with 10 unique catalog recommendations. When the onboarding favorite brand is set, up to four of those watches come from that brand, then iconic collector pieces fill the rest.
- Horizontal Matte Chalk discovery tabs: `Saved (N)` when the collector has targets, `For you`, `All` grouped by brand, and one tab per catalog brand.
- Discovery cards are equal-height 2-column Editorial Floating Caption tiles: a portrait-square studio tile (~1:1.08, ~190 pt on a 393 pt phone) with 3 pt vertical and 8 pt horizontal padding and a transparent watch PNG filling ~94–96% of the tile height, single-line left-aligned unbolded `Brand Model` with tail truncation (model only on brand tabs), 14 pt JetBrains Mono market value, and a bare heart. Hearts are 22 pt in `textPrimary` (dark in Light mode, white in Dark mode): outline when unsaved, filled when saved. Saved cards never draw a green border. Missing photos use a titanium silhouette. The save toast sits 12 pt above the tab bar with `Set target`; the removal toast offers `Undo`.
- Tapping a Wishlist card opens `WishlistDetailView`, built on the same `WatchDetailPage` as Collection Watch Detail, with target price, notes, a pinned save button, and Move to Collection. Only the heart saves or removes. Header search filters the catalog.
- Move to Collection is atomic in `LocalWatchAppService`. If the current plan is at its watch cap, the paywall opens and the wishlist item stays put.
- Rank still persists locally for saved order.
- Price tracking: alert when a wishlisted watch's tracked price drops (needs the price data source).
- Data: watch profile data needs a licensed or permitted source. Earlier research found Chrono24, auction houses and others bar scraping in their terms.

### Feature 3: Social Feed

**UI**

- Similar to Beli: see people's ratings of different watches with a description
- Messaging / inbox at the top

**Functionality**

- Post takes (image + description + rating) and interact with others (liking + commenting)
- Refer 3 friends to unlock
- Follow + message people within the messaging tab

**How to build it**

- Feed item: avatar, name, watch photo, rating, description, likes, comments, time.
- Post a take: image, watch (from collection, wishlist or search), rating, description.
- Unlock by inviting 3 friends, or by holding a paid Monthly, Annual, or Lifetime plan: show progress ("1 of 3 friends joined"), share link, and count only friends who install and sign up. A lapsed plan locks the Feed again unless three friends already joined. Playbook referral pattern: give a week, get a week, via Superwall offer codes.
- When Supabase is configured, `FeedSync` loads real collector posts, likes, comments, report/block, wrist-shot Storage URLs, and the server invite gate. Locked Feed still seeds or previews three collector posts, then opens the Collector Pass Tray. Local-first Phase 3: locked Feed seeds the sample collector posts and lets the collector scroll the first three. Below the third post, a blurred teaser of the next post appears and a bottom Collector Pass Tray slides up with `Unlock the Feed`, a pyramid of Friend 2 / Friend 1 / Friend 3 slots, the persisted invite code, a Copy pill, Share invite, Redeem a friend's code, and a close `×`. Compose stays locked until three friends join or the collector is on a paid plan. After unlock, the full wrist-shot feed supports compose (gallery photo, wrist shot, or a Collection or Wishlist watch), an optional 0.0–10.0 rating in 0.1 steps stored as integer tenths, likes by heart or double tap, Report Post, and Block User. Compose keeps Publish in a bottom inset that stays above the keyboard. Blocked authors disappear immediately. If every author is blocked, Feed shows "Your feed is quiet" with Manage Blocked Users. The teaser has a fixed height, so the Feed always stops at the same point and the tray always opens there. Posts open to a comment thread with replies and `@username` mentions; a locked Feed is read-only except on your own posts. Names and mentions open a collector profile with posts and watches, never prices. A bell in the header lists likes, comments, replies, and mentions. Comments, notifications, and follows are local until the backend lands.
- Pass 4B / 5C messaging: Feed header keeps a messages icon (`feed-messages`) with a `#006039` unread dot, including on the invite gate. Each collector post has a neutral Message button. Inbox lists seeded 1:1 collector threads with avatar, name, preview, timestamp, and unread dot. Opening a thread marks it read. The thread shows collector name and handle, left-aligned incoming bubbles, right-aligned outgoing bubbles, compact timestamps, conversation starters, tap-to-react emoji, and `MessageComposerBar`. Threads are collector-to-collector; older `watch_context` payloads still decode. When Supabase is configured, `LiveMessagingStore` persists threads, retries failed sends, and refreshes from Realtime. `-UITestMode` and unconfigured builds keep `MockMessagingStore`.
- Paid Monthly, Annual, and Lifetime skip the invite gate. See `docs/decisions/0092-paid-feed-unlock.md`.
- Messaging: inbox at top, 1:1 threads, follow from profile. Report and block on posts, comments and messages (App Store requires a report option for user content). The server now keeps threads, messages, unread counts, and report checks; see `docs/decisions/0081-live-messaging-rls.md`. iOS uses `LiveMessagingStore` when Supabase is configured.

### Profile

**UI**

- Name, profile picture, bio
- Badges based on collection value / subscription tier
- Collection value (+ P&L)
- Collection (watches displayed)

**How to build it**

- Header with name, photo, bio, badges, follower counts; collection grid below.
- Collection value and P&L visible to others only if the owner allows it. Earlier research found collectors worry about exposing valuable collections.
- Settings: edit profile, subscription, Restore Purchases, notification controls, Delete Account.
- Profile tab (current): identity, total collection value, neutral tiles for U.S. rank, posts, followers, following, and the watch worn today (or `Log a wrist check`), and Edit Profile, then Collection, Wishlist, and Posts. A gear at the top right opens Settings. You can follow collectors, and edit or delete your own posts. The Feed splits into `For you` and `Following`. A Leaderboard tab between Feed and Profile ranks collectors by collection value. Other collectors see your watches and wishlist without prices, and your collection total unless you hide it in Edit Profile. This replaces the settings-first layout in the notes below.
- Local-first Phase 3 Profile: editable display name and handle, collection stats (watches, portfolio value, friends invited `X/3`), Restore Purchases, Blocked Users with Unblock, and a two-step Delete Account that wipes `LocalStore` and returns to the onboarding hook. Wear counts and the daily wear reminder are gone from Profile. Tester controls switch feed lock (`0/3`, `2/3`, `3/3`), Monthly / Annual / rescue tiers, demo collection, and onboarding reset.
- Pass 2B Profile: circular avatar, plan label (`Free plan · up to 10 watches`, `Annual plan`, `Monthly plan`), Upgrade pill, mock Continue with Apple / Google rows, icon-led Collection / Preferences / Account cards, and a single Portfolio value row. Pass 5A drops the `Your Profile` title so the avatar and name lead.
- Phase 4 QA: empty Collection keeps its full page with one add row, and Wishlist stays on the always-alive discovery grid; Free 10-watch cap opens the paywall from Add Watch and from Wishlist Move to Collection without dropping the wishlist item; a corrupt `store.json` recovers to a clean default; Paywall Terms and Privacy open in-app legal sheets.
- Pass 2B Profile plan labels read from entitlement state: `Free plan · up to 10 watches`, `Monthly plan`, `Annual plan`, and `Annual plan rescue` when `EntitlementState.offer` is `.rescue`.
- Profile uses grouped rounded cards with hairline dividers. Tester button identifiers stay on each control. The plan label owns `profile-membership-copy`, Upgrade owns `profile-upgrade`, and Edit Profile presents from one sheet route. Collection and Profile keep the last rows scrollable above the floating tab bar.

## 4. Paywall and monetization

- Tiers: freemium with Annual at `$49.99/year` shown as `$4.16/mo`, Monthly at `$9.99/mo`, and Lifetime at `$149.99`.
- `PricingCatalog` is the integer-cent source of truth for list prices, `$/mo` equivalents, Save 58% annual anchoring, and the 50%-off first-year rescue math: Annual `$4.16/mo` billed `$49.99/year`, Monthly `$9.99/mo` billed monthly, Lifetime `$149.99`, Annual rescue `$2.08/mo` billed `$24.99/year`.
- Placement (Playbook): paywall right after the personalizing screen. Placements: `onboarding_end`, `feature_gate`, `settings_upgrade`.
- Primary paywall: five fanned watches over a goal-based title, one benefit line, Annual pre-selected with a Save 58% pill above Monthly and Lifetime, then a connected and dated trial timeline, a pinned `Start 7-day free trial` CTA, and 11 pt footer copy for renewal plus `Restore Purchases · Terms · Privacy`. All three plan cards stay fully visible above the CTA without scrolling. Timeline captions stay on one line with a gap above that CTA on iPhone 16e.
- Tapping the primary paywall `X` shows the 50%-off Annual rescue paywall once per paywall session. The paywall drops away, a gift lands, and opening it throws confetti, the lid drops back on, and a ticket shows `50% off`, `$24.99/year` beside struck-through `$49.99/year`, `$2.08/mo`, and `Claim 50% off`. Its `X` continues on the 10-watch Free tier. The Annual `Save 58%` pill stays fully visible.
- Show yearly price per week or month equivalent; at most one shorter option; free trial (3 or 7 days) with a reminder before it ends; one discounted yearly offer shown once on abandon.
- Free tier capped (Playbook: any free tier is capped daily). Define what freemium includes.
- Paywall must show price, period, trial length, auto-renews until cancelled, Terms and Privacy links, Restore Purchases, and a visible close button.
- Superwall for remote paywalls and A/B tests of price, trial length and design. Entitlements written only by verified webhooks; the app checks `GET /me/entitlements`. StoreKit 2 sells the `PricingCatalog` products, Restore Purchases syncs the App Store, and the last entitlement stays cached offline.
- Enroll in Apple's Small Business Program (15% commission under $1M a year).

## 5. Retention

Playbook habit loop: trigger, one small action, reward, investment. Yearly subscribers renew only if the app is a habit.

- Triggers: wishlist price-drop alerts, new takes from people you follow, weekly collection value change. Push at the user's usual hour, respecting time zones and quiet hours.
- Small action: check collection value, add a watch to the wishlist, post or rate.
- Reward: portfolio change, new recommendations, likes and comments.
- Investment: collection history, wishlist, ratings, follows.
- Weekly recap ("This week your collection…"), also exported as a share card.
- Lifecycle email: welcome, day-3 tip, trial ending (always), win-back.
- Review prompt after a win, such as the second watch logged or the first portfolio view.
- Every push must be useful; users control frequency; measure opt-in and push to open.

## 6. Distribution

- Invite loop: Feed unlock after inviting 3 friends, with a share link and progress.
- Share cards (Playbook): collection value chart, a watch profile or a take exported as a 9:16 image with logo and link. Every share is a landing page.
- Universal links open the app or fall back to a web page.
- Short-form video: show photo to identified model and value in 2 seconds; 3 to 5 formats; post daily; remix winners.
- Creators: hire on SideShift and Trybe; DM watch influencers with a flat price per post, a link and a free subscription; one tracking link each.
- Validate before or during build (Playbook Phase 0): 10 to 15 short videos with a mockup demo and a waitlist for one week. Signal: saves, shares, "what app is this?", waitlist at least 10% of visitors.
- App Store listing: title `TimeBox: Collection Tracker`, home-screen name `TimeBox`, top keywords in title and subtitle, icon readable at 60 px, first 3 screenshots with real UI and big captions, 15 to 30 second preview video. The shipped icon is the white isometric `TB` cube on `#006039` with Soft Tuck alignment and three straight-line cuts on the `B` right edge (`AppIcon.appiconset/timebox-appicon-1024.png`); the vector master is `docs/brand/timebox-appicon.svg`.
- Playbook benchmark (est.): 30% of downloads start a trial and 30% of trials pay, at its $30 a year price. Measure your own rates.

## 7. Metrics

- Install-to-trial
- Trial-to-paid
- Activation rate (logged 2+ watches)

Add (Playbook):

- Event names (Playbook, `snake_case`): `app_opened`, `onboarding_step`, `onboarding_step_completed`, `first_value_seen`, `trial_reminder_scheduled`, `setup_step_opened`, `setup_dismissed`, `tour_started`, `tour_finished`, `onboarding_completed`, `paywall_viewed`, `trial_started`, `subscription_started`, `core_action`, `ai_call`, `share_tapped`, `referral_sent`, `review_prompted`, `error`. Add `watch_added`, `wishlist_added`, `take_posted`, `feed_unlocked`.
- Every user-visible feature ships with its event.

## 8. Design

- Pick 2 or 3 reference apps for this product type. Playbook reference table: money apps (Copilot Money) for clear charts; marketplace apps (Depop, Airbnb) for swipeable cards and trust signals; scan apps (Cal AI, PictureThis) for instant camera and fast results.
- Collect screenshots from the App Store and full flows from Mobbin and Screens Design; write a short teardown per reference (flow, layout, type, spacing, palette, motion, copy).
- Pick one reference per screen, not per app. Copy patterns, not assets.
- Principles (Playbook): one primary action per screen; tap response under 100 ms; skeletons while loading; haptics on important taps; Dynamic Type, VoiceOver labels, 44 pt tap targets; honest trials and easy cancel.
- Design tokens first: color (light and dark), type scale, spacing, radius, motion. Kit: Button, Card, Sheet, ListRow, Input, Paywall, EmptyState, Toast.
- Seed-watch artwork uses bundled transparent `watch-<slug>` PNGs in `Assets.xcassets`, trimmed to the opaque watch with a 10 px safety margin and resolved by `WatchArtworkView` on Light and Dark surfaces.
- Earlier Mobbin searches for this project failed because the Mobbin connector requires a paid plan.
- Current iOS kit lives in `AppTheme` (`apps/ios/WatchApp/DesignSystem/AppTheme.swift`). Visual identity, exact tokens, UI invariants, tactile motion, haptics, and the pre-merge critique live in `DESIGN.md`. Pass 2A is the systemic design foundation: mono type, borderless artwork, compact same-row headers, and the two-step Wishlist flow. Pass 2B adds onboarding icons and marketplace marks, Monthly vs Annual paywall anchoring, and an icon-led Profile. Pass 3A adds borderless tactile surfaces, tighter title tracking, icon-first buttons, Paywall `X` dismiss, single-line Watch Detail titles, and Wishlist profile actions. Pass 3B bundles Style A icons, 14 watch renders, Light/Dark logos, tactile onboarding with a brand-keyed scan demo, and a promotional rescue gift paywall. Cold start spins the cube, bursts it into watches, and pulls them back in (`docs/decisions/0039-splash-spin-and-watch-burst.md`). The finalized TimeBox App Icon is documented in `DESIGN.md` and `docs/decisions/0014-timebox-app-icon.md`. Engineering rules live in `.cursor/rules/watchapp-design-and-engineering.mdc` and point at `DESIGN.md`. Additive SwiftUI craft lives in `.cursor/skills/swiftui-design-craft/SKILL.md` and is subordinate to `DESIGN.md`. Pass 4D keeps the Soft Tuck splash cube on the same full-screen center as `UILaunchScreen`. flat emerald buttons is the canonical button language: flat emerald primary fills, Hairline Ghost secondary buttons, optically centered icons, and shared press physics. Pass 5A removes the circular well around Add `plus` glyphs, restyles inputs as white surfaces with a soft shadow, strips redundant chrome titles, deletes wear-log UI, and scales transparent watch artwork. Pass 5B adds Collection list / two-column / three-column layouts, a celebratory Add Watch bar, and a custom Share your collection pop-up. Pass 5C replaces native sheets with custom pop-ups, opens Add Watch camera-first, groups the catalog All tab by brand, redesigns Building your collection, and makes Messaging collector-to-collector. Scan identify now shares Try Identify, Identifying, and Result Reveal across onboarding and Add Watch, and every scroll surface hides visible indicators. Collection uses one cycling view-mode button, unclipped sort-pill glow, and a top safe area under the status bar. Labeled buttons show a bare icon with no circular well. Editorial UI polish adds studio-tile floating captions, Collection Editorial Rail, Wishlist Matte Chalk, and a full-screen Share Collection poster with a 12-watch editor. App language uses bundled Inter, with SemiBold headers; prices, references, and metrics stay on JetBrains Mono, except the Collection total and paywall headline, which use Instrument Serif Regular. Option 2 Hairline Ghost is the canonical secondary button style. Two-column watch cards use a taller portrait-square studio tile so the watch fills most of the stage. Bundled watch cutouts are trimmed to the opaque silhouette, and studio tiles use 3 pt vertical padding so the watch fills about 94–96% of the tile height. Add Watch camera uses Option 3 Minimalist Halide HUD.

## 9. Tech stack

- Agent workflow is shared through `AGENTS.md`: isolated implementation worktrees, explicit file ownership, focused canonical documentation, and human-reviewed draft PRs. `make setup` and scoped `make check` commands wrap existing tools; local backend resets/checks queue across worktrees. See `docs/development.md` and decision 0111. `docs/releasing.md` makes the daily TestFlight goal a human-run procedure with candidate verification.

- Playbook build rules: core loop end to end on day 1; ship to TestFlight daily; park non-launch ideas in a later list; staging first; keys never in the app.
- AI rules: calls only from the server; timeout and fallback model; log cost per call; per-user quotas; validate model output.
- This repo starts on Supabase (Postgres, Auth, Storage, Edge Functions) and SwiftUI for iOS. See `docs/decisions/0001-supabase-backend.md`.
- Collection, Wishlist, and Profile sync to Supabase in the background. Edits show at once and work offline; two devices that edit different fields of one watch both keep their edits. See `docs/decisions/0061-offline-first-cloud-sync.md`. An app nobody touches sends nothing, and opening the Feed asks for new posts. See `docs/decisions/0075-an-idle-app-does-nothing.md`.
- The iOS Xcode project is generated from `apps/ios/project.yml` so parallel work does not collide on `project.pbxproj`. See `docs/decisions/0002-xcode-project-structure.md`.
- `SchemaContractTests` keep Swift models aligned with all ordered `supabase/migrations/*.sql` files. GitHub Actions runs `WatchAppTests` and Supabase backend verification on pull requests, including recursive `_shared` scan unit tests and `tools/scan-lab` tests. See `docs/backend.md`, `docs/decisions/0059-supabase-backend-infrastructure.md`, and `docs/decisions/0079-scan-unit-tests-in-ci.md`.
- An internal admin dashboard in `apps/admin` reads AI spend, scan metrics, and `app_config` through admin-only RPCs. Runtime scan and price functions still use the current hardcoded values. See `docs/decisions/0082-admin-dashboard.md`.

## 10. Security, privacy and store review

- In-app account deletion that also deletes server data; Sign in with Apple wherever Google sign-in is offered.
- Report and block for posts, comments and messages; moderate user content.
- Rate-limit auth, AI scans and uploads; validate uploads by size and type.
- Privacy Policy and Terms published; accurate privacy labels including analytics events.
- Value estimates shown as estimates with sources, no guaranteed outcomes.

## 11. Decisions to lock

- Backend: Supabase (chosen for the initial build) or Cloudflare (playbook default). See `docs/decisions/0001-supabase-backend.md`.
- Xcode project: generated from `project.yml` (chosen). See `docs/decisions/0002-xcode-project-structure.md`.
- Brand name: TimeBox, App Store listing TimeBox: Collection Tracker. See `docs/decisions/0012-brand-name-timebox.md`.
- Free trial length, and what the freemium tier includes.
- Whether inviting 3 friends unlocks the Feed for free users, subscribers, or both.
- Price data source for collection value, wishlist tracking and watch profiles.
- Whether the server should also default the collection total to public. Both the app and `profiles.show_collection_value` now default to public (`true`).

## Sources

- AI App Playbook: README, AGENTS.md and chapters 00 to 13.
