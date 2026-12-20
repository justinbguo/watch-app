# Watch App: agent guide

## App

For watch collectors, Watch App turns a photo of a watch into its model, value over time, and a collection portfolio in seconds.

UX references: Copilot Money (portfolio charts), Depop / Airbnb (swipeable cards), Cal AI / PictureThis (camera to fast result). Domain watch-outs: licensed price data (label sample values until a source is chosen), collection-value privacy, App Store report/block for user content, Sign in with Apple if Google sign-in is offered.

Standard: $120/year. Premium (10+ watches): $360/year. Free trial length is still an open product decision. Track install-to-trial, trial-to-paid, and activation (logged 2+ watches).

## Stack (nothing else)

- Backend: Supabase (Postgres + Auth + Storage + Edge Functions). This overrides the playbook Cloudflare default. See `docs/decisions/0001-supabase-backend.md`.
- Data access: thin service boundaries (`SupabaseService` on iOS; Edge Functions on the server). No ORM. Schema lives in `supabase/migrations/*.sql`.
- Auth: Supabase Auth. Anonymous use first where the product allows it, then Sign in with Apple, Google, and email. Account deletion must delete server data.
- Storage: Supabase Storage buckets `watch-photos` and `avatars`. Validate upload size and type.
- AI: DeepSeek via OpenRouter by default, OpenAI as fallback. Calls only from Edge Functions. Timeout, fallback model, per-user quotas, validate model output, log cost.
- Payments: Superwall on mobile. `entitlements` is the server source of truth, written only by verified webhooks. The app reads its own entitlement row.
- Analytics: `events` table (`snake_case` names). Every user-visible feature emits an event.
- iOS: SwiftUI (`apps/ios`). Android (React Native) is parked in `docs/later.md`.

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
| Open iOS app | `open apps/ios/WatchApp.xcodeproj` |
| Build iOS (simulator) | `xcodebuild -project apps/ios/WatchApp.xcodeproj -scheme WatchApp -destination 'platform=iOS Simulator,name=iPhone 16' build` |

Humans only: production deploys, production data changes, App Store submission.

## Rules

1. Run the relevant checks before done. iOS: build in Xcode (or `xcodebuild`) and look at the screens you changed. SQL: apply migrations on a local Supabase (`supabase db reset`).
2. Ask before adding dependencies or vendors. Do not introduce a second backend, a second auth provider stack, or an ORM.
3. Keep database, auth, and storage calls behind thin service boundaries so a future backend migration stays localized.
4. AI keys never ship in the iOS app. Stream or return identification results from the server. Log every AI call (`ai_call`) with cost.
5. Use existing design tokens and components in `apps/ios/WatchApp/DesignSystem/`.
6. Every user-visible feature emits an event.
7. Schema changes are SQL migrations, staging first. Enable RLS and write explicit policies and GRANTs for every new `public` table.
8. Never touch production data, deploy to production, or commit secrets. Never put the service role key in a client.
9. Decisions go in `docs/decisions/NNNN-title.md`. Park non-MVP work in `docs/later.md`.
10. Entitlements are written only by verified Superwall / App Store webhooks.

## Done means

Works in the running iOS app (or local Supabase for schema-only work), migrations apply cleanly, RLS policies match the access model, events fire for user-visible features, and the PR says how you verified.
