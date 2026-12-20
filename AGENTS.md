# Watch App: agent guide

## App

For watch collectors, Watch App turns a photo of a watch into its model, value over time, and a collection portfolio in seconds.

UX references: Copilot Money (portfolio charts), Depop / Airbnb (swipeable cards), Cal AI / PictureThis (camera to fast result). Domain watch-outs: licensed price data (label sample values until a source is chosen), collection-value privacy, App Store report/block for user content, Sign in with Apple if Google sign-in is offered.

Annual: $119.88/year, shown as $9.99/mo with "Billed $119.88/year" and a Save 50% anchor against Monthly. Monthly: $19.99/mo, billed monthly. A 35%-off first-year rescue offer on Annual is $77.88/year ($6.49/mo). `PricingCatalog` is the integer-cent source of truth for those amounts. Free holds 3 watches; Monthly and Annual hold 10. Free trial length is still an open product decision. Track install-to-trial, trial-to-paid, and activation (logged 2+ watches).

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
| Push migrations (staging) | `supabase db push` |
| Serve Edge Functions | `supabase functions serve` |
| Regenerate Xcode project | `apps/ios/scripts/generate-project.sh` |
| Open iOS app | `./apps/ios/scripts/generate-project.sh` then `open apps/ios/WatchApp.xcodeproj` |
| Unit + schema contract tests | `xcodebuild test -project apps/ios/WatchApp.xcodeproj -scheme WatchApp -destination 'platform=iOS Simulator,id=<UDID>' -only-testing:WatchAppTests` |
| UI verification | `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh` |

Pick a simulator UDID from `xcrun simctl list devices available`. Do not assume a device name exists on every Mac or GitHub runner.

Humans only: production deploys, production data changes, App Store submission.

## Living Documentation

Every PR that changes architecture, data models, folder layout, verification scripts, or product behavior MUST update these in the same PR before merge:

- `AGENTS.md`
- `CLAUDE.md`
- `docs/brief.md`
- `docs/decisions/`
- `.cursor/skills/`

If a change makes any of those files wrong, the PR is not done.

## Rules

1. Run the relevant checks before done. iOS: `WatchAppTests` (including `SchemaContractTests`) and, for UI changes, `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh`. SQL: apply migrations on a local Supabase (`supabase db reset`). GitHub Actions runs `WatchAppTests` on every pull request and on pushes to `main` (`.github/workflows/ios-ci.yml`).
2. Ask before adding dependencies or vendors. Do not introduce a second backend, a second auth provider stack, or an ORM.
3. Keep database, auth, and storage calls behind thin service boundaries so a future backend migration stays localized.
4. AI keys never ship in the iOS app. Stream or return identification results from the server. Log every AI call (`ai_call`) with cost.
5. Use existing design tokens and components in `apps/ios/WatchApp/DesignSystem/`.
6. Every user-visible feature emits an event.
7. Schema changes are SQL migrations, staging first. Enable RLS and write explicit policies and GRANTs for every new `public` table. Update Swift `CodingKeys` and `SchemaContractTests` in the same PR.
8. Never touch production data, deploy to production, or commit secrets. Never put the service role key in a client.
9. Decisions go in `docs/decisions/NNNN-title.md`. Park non-MVP work in `docs/later.md`.
10. Entitlements are written only by verified Superwall / App Store webhooks.
11. Treat `apps/ios/project.yml` as the source of truth for the Xcode project. Never hand-edit `project.pbxproj`. After adding sources or changing targets, run `apps/ios/scripts/generate-project.sh` and commit the generated project.
12. Follow the Living Documentation rule above.

## Schema contract

`apps/ios/WatchAppTests/SchemaContractTests.swift` reads `supabase/migrations/0001_initial_schema.sql` from disk and checks Swift `CodingKeys` and enum raw values against Postgres columns and `CHECK (... IN (...))` constraints.

Intentional client-only fields, documented in that test:

- `Watch.artwork_style` and `Watch.currency_code`
- `WishlistItem.currency_code`, `WishlistItem.rank`, and `WishlistItem.artwork_style`
- `WearLogEntry` (`wear_logs` is not a table in `0001_initial_schema.sql`; entries persist in the local JSON store)
- `Profile.handle` (local collector handle; `profiles` has no handle column yet)
- `FeedPost` display fields: `author_display_name`, `author_handle`, `watch_name`, `artwork_style`, `photo_path`, `rating_tenths`, `like_count`, `liked_by_me`. Postgres `feed_posts.rating` stays a 1...10 smallint; the client stores 0.0...10.0 ratings as integer tenths.
- `Referral.invitee_display_name` and `BlockedUser.display_name` / `BlockedUser.handle`
- `UserProfile` is a computed Profile-tab snapshot, not a table

Money stays integer cents in Swift (`costCents`, `estimatedValueCents`, and so on). Postgres stores those amounts as `numeric(12, 2)` dollars on `cost`, `estimated_value`, `estimated_price`, `preferred_price_min`, and `preferred_price_max`. CodingKeys use the SQL column names. Convert at the service boundary when a live Supabase client lands.

## Done means

Works in the running iOS app (or local Supabase for schema-only work), migrations apply cleanly, RLS policies match the access model, events fire for user-visible features, `WatchAppTests` pass, living docs match the change, and the PR says how you verified.

## Local-first iOS (current)

The shipping iOS client uses `LocalWatchAppService` and a JSON `LocalStore` behind the `SupabaseService` protocol. Collection, Wishlist, Feed, and Profile persist on device. Social Feed stays locked until three friends join (`inviteGate` / `feed_unlocked_at`). Report and block hide user content immediately. If every author is blocked, Feed shows a quiet empty state with Manage Blocked Users. A corrupt or unreadable `store.json` recovers to a clean default. Free holds 3 watches; Add Watch and Wishlist Move to Collection open the paywall at the cap and keep the wishlist item. Delete Account wipes the local store and returns to onboarding.

Paywall: `PricingCatalog` owns Monthly and Annual cents, `$/mo` equivalents, 50% annual savings, 35%-off rescue cents, and product IDs. The primary paywall pre-selects Annual at `$9.99/mo` billed `$119.88/year`, lists Monthly at `$19.99/mo`, and uses compact JetBrains Mono prices so the trial CTA sits high on the screen. The Annual `Save 50%` pill stays untruncated. Tapping the top-right `X` (`paywall-close`) shows the 35%-off Annual rescue paywall once per paywall session (`$6.49/mo`, billed `$77.88/year`). Rescue is visually distinct: a 3D gift hero (`rescue-gift-3d`), `35% off` badge, headline `A welcome gift for your collection`, struck-through `$119.88/year`, Style A value rows, and `Claim 35% off`. Rescue claims persist `EntitlementState.offer = .rescue` so Profile shows `Annual plan rescue`. Tapping rescue `X` (`rescue-close`) or Continue free returns to the 3-watch Free tier.

Design system: adaptive `AppTheme` follows iOS Light and Dark appearance. Canvas, elevated card, secondary surface, hairline, primary/secondary/tertiary text, and positive/negative deltas are semantic tokens. Resting cards use `tactileCard` / `tactileOption`: Light `#FFFFFF` on `#F4F5F3`, Dark `#131A16` on `#0B100D`, with a soft bottom lip and no resting stroke. Selected plans, options, and chips get a `#006039` / `#3DDC97` border. Primary buttons fill with `#006039` and white label text in both appearances. Light-mode accents use `#006039`; Dark mode uses the high-contrast emerald token for icons, links, highlights, and positive deltas. Headlines and body copy stay Helvetica (`Helvetica-Bold` for bold/semibold/medium tokens, `Helvetica` for regular). Screen titles use `AppTheme.Tracking.title` (`-0.6`). Prices, deltas, references, and hero balances use bundled JetBrains Mono through `AppTheme.Typography.mono(size:weight:)`, with `AppTheme.Tracking` tokens (`hero`, `title`, `numeric`, `headline`, `tight`). Section labels stay in sentence case. Primary and secondary buttons use a 54 pt minimum height, press-scale feedback, and disabled/loading states. Close actions use an `xmark` icon. Tab roots keep each `NavigationStack` mounted in a state-driven container under an icon-only `FloatingIconTabBar` with accessibility labels `Collection` / `Wishlist` / `Feed` / `Profile` and identifiers `tab-collection` / `tab-wishlist` / `tab-feed` / `tab-profile`. Compact `TabScreenHeader` rows put the screen title and icon-first `Add` / `Post` on the same line. `Haptics` fires on tab switches, button presses, and option selection, and no-ops in tests.

Artwork: fourteen transparent collectible PNGs ship in `Assets.xcassets` as `watch-<slug>` for Rolex Submariner 124060, Omega Speedmaster Professional, Tudor Black Bay 58, Cartier Santos Medium, Seiko SKX007, Grand Seiko Snowflake, Audemars Piguet Royal Oak 15500ST, Breitling Navitimer B01, Casio G-Shock GA-2100, IWC Portugieser Chronograph, Jaeger-LeCoultre Reverso Classic, Panerai Luminor Marina, Patek Philippe Nautilus 5711/1A, and TAG Heuer Monaco Calibre 11. `WatchArtworkView` resolves `watch-<slug>` from catalog id, brand/model/reference, watch name, or artwork style, sits on a clear background with no border or inner tile, and falls back to a minimal placeholder. Style A enamel icons (`icon-*`) and `rescue-gift-3d` use original rendering. Watchmaker and marketplace logos are 512×512 square marks with Light and Dark luminosity variants, shown in a square `BrandLogoView` on brand tiles and buy-location rows.

Onboarding is a data-driven `OnboardingFlow` of `OnboardingStep` values. After the welcome screen, the sequence asks collector goal, favorite brand (18-maker grid), collecting years, price-check frequency, and buy locations; then runs a three-screen mock scan keyed to the favorite brand, a social-proof slide, and `Personalizing your experience` before the paywall. A progress bar with an inline `chevron.left` back button appears after the welcome step. Option cards and brand tiles use borderless tactile 3D surfaces, Style A icons, and real logos. Structured answers persist in `OnboardingAnswers` on `OnboardingState`. Normal launches hold personalizing for about 3.8 seconds; `-UITestMode` keeps it visible for about 900 ms.

Collection uses a Robinhood-style full-bleed portfolio chart: hero balance, a single delta line, no grid or axis labels, adaptive `#006039` / emerald stroke (red when the selected range is down), drag-to-scrub with `Haptics.selection()`, and `1M` `3M` `6M` `1Y` `ALL` pills. Profile and Collection drop nested cards for grouped rows and hairline dividers. Profile uses a two-tone `Your Profile` header, plan label, Upgrade pill, mock Apple / Google continue rows with leading marks, and icon-led Collection / Preferences / Account cards. Tester controls keep identifiers on each button. Collection and Wishlist rows showcase borderless `WatchArtworkView` PNGs. Collection rows always render the brand line, including Omega on Speedmaster, and drop a repeated brand prefix through `WatchNameFormatting`. Watch Detail shows Brand + Model on one line. Wishlist list cards stay clean; tapping a row opens `WishlistDetailView`, where Move to Collection, Edit, and Delete live. Wishlist add is a two-step catalog picker plus target price and notes, with `Add custom watch` as the fallback. Scrollable tabs keep generous clearance above `FloatingIconTabBar`.

Current verification: `WatchAppTests` 87 tests, `WatchAppUITests` 16 tests.
