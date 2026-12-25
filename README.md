# TimeBox: Collection Tracker

For watch collectors, TimeBox turns a photo of a watch into its model, value over time, and a collection portfolio in seconds. The App Store listing name is TimeBox: Collection Tracker. The home-screen display name is TimeBox.

This repo is the local-first MVP: product docs, a Supabase schema with Row Level Security, and a SwiftUI iOS app with onboarding, Collection, Wishlist, Social Feed, and Profile.

## Layout

```
DESIGN.md                 Visual, motion, and UI-critique source of truth
AGENTS.md                 Agent guide (also imported by CLAUDE.md)
docs/brief.md             Product brief
docs/brand/               TimeBox brand masters (`timebox-appicon.svg`)
docs/decisions/           Architecture decision records
docs/later.md             Post-MVP parking lot
supabase/                 Local config and SQL migrations
apps/ios/                 SwiftUI iOS app (project.yml generates WatchApp.xcodeproj)
```

## Stack

- **iOS:** SwiftUI
- **Backend:** Supabase (Postgres, Auth, Storage, Edge Functions)
- **AI identification:** OpenRouter (DeepSeek default) or OpenAI, called only from the server
- **Paywalls:** Superwall. `PricingCatalog` lists Annual at $119.88/year ($9.99/mo) and Monthly at $19.99/mo, plus a 35%-off first-year Annual rescue offer at $77.88/year ($6.49/mo). `entitlements` is the server source of truth.

Android (React Native) is out of scope for this scaffold. See `docs/later.md`.

## Local setup

### 1. Environment

```bash
cp .env.example .env
```

Fill in values locally. Do not commit `.env` or any real keys.

### 2. Supabase

Install the [Supabase CLI](https://supabase.com/docs/guides/cli), then from the repo root:

```bash
supabase start
supabase db reset
```

`supabase start` prints the local API URL and anon key. Put those in `.env` as `SUPABASE_URL` and `SUPABASE_ANON_KEY`. Keep `SUPABASE_SERVICE_ROLE_KEY` on the server only.

Studio is at [http://127.0.0.1:54423](http://127.0.0.1:54423).

### 3. iOS

Requires a Mac with Xcode 15 or later. From the repo root:

```bash
./apps/ios/scripts/generate-project.sh
open apps/ios/WatchApp.xcodeproj
```

Then select the **WatchApp** scheme and an iPhone simulator, and Run.

The Xcode project is generated from `apps/ios/project.yml`. Do not hand-edit `project.pbxproj`. `WatchAppTests` (217 tests, including `SchemaContractTests`, `LocalStoreResilienceTests`, `WatchArtworkAssetTests`, `OnboardingFlowTests`, `CatalogBrandMappingTests`, `PricingCatalogTests`, `ProfilePreferencesTests`, `WatchCatalogTests`, `AddWatchFlowTests`, `ConfirmWatchPresentationTests`, `MessagingStoreTests`, `SoftEnamelButtonTests`, `CollectionViewModeTests`, `CollectionShareRendererTests`, `WatchScanFlowTests`, `WishlistDiscoveryTests`, demo-cap replacement coverage, typography/tracking coverage, brand-prefix display, Wishlist target and notes editing, Profile pop-up routing, Feed preview-gate coverage, paywall copy coverage, and chart formatting coverage) run in GitHub Actions on pull requests that change the app, the migrations, or the workflow. `WatchAppUITests` has 33 simulator journeys.

The iOS app uses `LocalWatchAppService`, so onboarding and the four-tab shell run without a live backend. Social Feed starts locked, previews three collector posts, then slides up the Collector Pass Tray (`Unlock the Feed`) after the collector scrolls past the third post. After three friends join, collectors can post wrist shots, like, report, and block. If every author is blocked, Feed shows a quiet empty state with Manage Blocked Users. Profile holds subscription, moderation, and Delete Account. Free holds 3 owned watches; demo sample watches do not consume that cap. Adding or moving a fourth owned watch opens the `$/mo` paywall and keeps the wishlist item. Dismissing that paywall shows a once-per-session 35%-off rescue offer.

Next iOS steps: add the Supabase Swift package, point a live `SupabaseService` at your project URL and anon key, and replace stub identification with an Edge Function call.

## Docs

- Design system: `DESIGN.md`
- Product brief: `docs/brief.md`
- Backend decision: `docs/decisions/0001-supabase-backend.md`
- Xcode project decision: `docs/decisions/0002-xcode-project-structure.md`
- Design-system decision: `docs/decisions/0011-design-md-source-of-truth.md`
- Brand name decision: `docs/decisions/0012-brand-name-timebox.md`
- App icon decision: `docs/decisions/0014-timebox-app-icon.md`
- App icon SVG master: `docs/brand/timebox-appicon.svg`
- Agent rules: `AGENTS.md`
