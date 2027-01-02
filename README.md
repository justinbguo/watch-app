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
- **AI identification:** Configured OpenAI/OpenRouter readers with cross-vendor fallback, called only from Edge Functions (`scanAiConfig` owns defaults)
- **Paywalls:** StoreKit 2 through `PurchaseServing`, with Superwall integration reserved at that boundary. `PricingCatalog` lists Annual at $49.99/year ($4.16/mo), Monthly at $9.99/mo, and Lifetime at $149.99, plus a 50%-off first-year Annual rescue offer at $24.99/year ($2.08/mo). `entitlements` is the server source of truth.

Android (React Native) is out of scope for this scaffold. See `docs/later.md`.

## Local setup

Run `make help` for setup and verification entry points. Start with `make setup` for iOS, `make setup SCOPE=backend`, or `make setup SCOPE=admin`. Existing environment files are preserved. See [the development workflow](docs/development.md) for isolated worktrees and checks, and [the release runbook](docs/releasing.md) for staging and TestFlight.

### 1. Environment

```bash
make setup SCOPE=backend
```

Fill in values locally. Do not commit `.env` or any real keys.

### 2. Supabase

Install the [Supabase CLI](https://supabase.com/docs/guides/cli), then from the repo root:

```bash
make backend-start
make backend-reset
```

The local startup prints the API URL and anon key. Put those in `.env` as `SUPABASE_URL` and `SUPABASE_ANON_KEY`. Keep `SUPABASE_SERVICE_ROLE_KEY` on the server only. Reset deletes local data; coordinate it with any other task using the shared local backend. The wrappers queue operations across worktrees.

Studio is at [http://127.0.0.1:54423](http://127.0.0.1:54423).

### 3. iOS

Requires a Mac with Xcode and an iOS SDK compatible with `apps/ios/project.yml`. From the repo root:

```bash
./apps/ios/scripts/generate-project.sh
open apps/ios/WatchApp.xcodeproj
```

Then select the **WatchApp** scheme and an iPhone simulator, and Run.

The Xcode project is generated from `apps/ios/project.yml`. Do not hand-edit `project.pbxproj`. `WatchAppTests` (including `SchemaContractTests`, `LocalStoreResilienceTests`, `WatchArtworkAssetTests`, `OnboardingFlowTests`, `CatalogBrandMappingTests`, `PricingCatalogTests`, `ProfilePreferencesTests`, `WatchCatalogTests`, `AddWatchFlowTests`, `ConfirmWatchPresentationTests`, `MessagingStoreTests`, `FlatButtonTests`, `CollectionViewModeTests`, `CollectionShareRendererTests`, `WatchScanFlowTests`, `WishlistDiscoveryTests`, demo-cap replacement coverage, typography/tracking coverage, brand-prefix display, Wishlist target and notes editing, Profile pop-up routing, Feed preview-gate coverage, paywall copy coverage, and chart formatting coverage) run in GitHub Actions on every pull request. `WatchAppUITests` holds the simulator journeys.

The iOS app uses `LocalWatchAppService`, so onboarding and the five-tab shell run without a live backend. Social Feed starts locked, previews three collector posts, then slides up the Collector Pass Tray (`Unlock the Feed`) after the collector scrolls past the third post. Three joined friends or paid Monthly, Annual, or Lifetime access unlocks posting and the full Feed. Report and block remain available for visible content. If every author is blocked, Feed shows a quiet empty state with Manage Blocked Users. Profile holds subscription, moderation, and Delete Account. Free holds 10 owned watches; demo sample watches do not consume that cap. Adding or moving an 11th owned watch opens the `$/mo` paywall and keeps the wishlist item. Dismissing that paywall shows a once-per-session 50%-off rescue offer.

Live HTTP services, cloud sync, catalog browsing, messaging, paired-photo identification and explicitly paid pricing are already implemented. Configure Debug through the optional gitignored `apps/ios/Secrets.xcconfig`; see [the iOS guide](apps/ios/README.md). Tests use offline fixtures, and Release needs explicit connection configuration.

The current integrated foundation is `ai-scan-2`. See [the integration audit](docs/audits/2027-01-02-branch-foundation.md) before reusing an older worktree or starting dependent work.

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
