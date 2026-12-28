# TimeBox Backend Runbook

## Layout

- `supabase/config.toml`: local Supabase ports, Auth, Storage buckets (`watch-photos`, `feed-photos`, `avatars`), and Edge Function JWT rules.
- `supabase/migrations/0001_initial_schema.sql`: initial core tables, helper functions, and storage policies.
- `supabase/migrations/0002_core_backend_schema.sql`: privacy hardening, least-privilege grants, catalog, settings, wear logs, comments, follows, notifications, Realtime messaging, AI quotas, and webhook idempotency.
- `supabase/migrations/0003_domain_rpcs.sql`: 18 atomic domain RPCs with pinned `search_path`.
- `supabase/migrations/0004_feed_sync_invite_gate.sql`: `get_invite_gate`, `get_feed_comments`, and locked-preview comment reads.
- `supabase/migrations/0005_market_pricing.sql`: `watch_references`, `watch_price_comps`, `watch_price_daily`, trimmed-median / EMA-30 valuation, and read-only RLS.
- `supabase/seed.sql`: idempotent seed for `watch_catalog`, 13-month `catalog_price_history`, and bundled market prices.
- `supabase/functions/`: Deno 2 Edge Functions (`health`, `me-entitlements`, `create-upload-url`, `identify-watch`, `superwall-webhook`, `delete-account`, `market-pricing`) and `_shared/` modules.
- `supabase/tests/`: pgTAP security penetration and domain workflow tests.
- `supabase/scripts/`: `verify-db.sh` and `verify-functions.sh`.
- `.github/workflows/supabase-ci.yml` pins Supabase CLI `3.8.0` and retries `supabase start` once if the local stack fails to bind its ports.

## Local verification

```bash
supabase start
supabase db reset
./supabase/scripts/verify-db.sh
(cd supabase/functions && deno check */index.ts _shared/*.ts && deno test --allow-env _shared/*.test.ts)
./supabase/scripts/verify-functions.sh
```

## iOS sync

`CloudSync` syncs `watches`, `watch_valuations`, `wishlist_items`, `profiles`, and `user_settings` over PostgREST. It uses `updated_at` as the row version, so keep the `set_updated_at` triggers. See `docs/decisions/0061-offline-first-cloud-sync.md`.

`FeedSync` pulls `get_invite_gate`, `get_feed`, and `get_feed_comments`, then pushes posts, likes, comments, follows, reports, and blocks. Wrist shots upload through `create-upload-url` into `feed-photos`. See `docs/decisions/0063-social-feed-sync-uploads-and-referrals.md`.

The iOS client reads Pro status from `GET /functions/v1/me-entitlements` after launch, purchase, and restore. `entitlements` stays writable only by the verified Superwall webhook. See `docs/decisions/0062-storekit-entitlement-sync.md`.

`MarketPricingClient` reads `watch_references` and `watch_price_daily`. Confirm Watch, Collection P&L, portfolio curves, and Wishlist targets use that cache when Supabase is configured, and fall back to local catalog estimates offline. See `docs/decisions/0064-market-pricing.md`.

Run the live test against a local stack:

```bash
TEST_RUNNER_SUPABASE_TEST_URL=http://127.0.0.1:54421 \
TEST_RUNNER_SUPABASE_TEST_KEY=<publishable key from supabase status> \
xcodebuild test -project apps/ios/WatchApp.xcodeproj -scheme WatchApp \
  -destination "platform=macOS,variant=Mac Catalyst" \
  -only-testing:WatchAppTests/CloudSyncTests CODE_SIGNING_ALLOWED=NO
```

## Security invariants

- Direct client reads on `watches`, `watch_valuations`, `wishlist_items`, `user_settings`, and `wear_logs` are owner-only.
- Public collector profiles run through `get_collector_profile(uuid)` and never expose watch cost, individual valuations, or private notes.
- `entitlements`, `ai_calls`, `webhook_events`, and `private.collection_summaries` cannot be written by `anon` or `authenticated`.
- `watch_references` and `watch_price_daily` are read-only for `anon` and `authenticated`. `watch_price_comps` stays `service_role` only.
- `SupabaseConfiguration` refuses `service_role` JWTs and `sb_secret_` keys on iOS.

## Staging deployment checklist

1. Create `.env.staging` (gitignored) with `SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD` (optional if saved in CLI), `OPENROUTER_API_KEY`, `OPENAI_API_KEY`, and `SUPERWALL_WEBHOOK_SECRET`.
2. Run `./supabase/scripts/deploy-staging.sh` (links project, pushes migrations, seeds catalog idempotently, sets secrets, deploys all 6 functions, and verifies `/functions/v1/health`).
3. Configure Superwall webhook URL to `https://<project-ref>.supabase.co/functions/v1/superwall-webhook`.
4. Enable Sign in with Apple in Supabase Auth dashboard.
5. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` in the iOS build configuration.
6. When a paid Apple Developer team is configured, add the Sign in with Apple capability (`WatchApp.entitlements`) and define `SIGN_IN_WITH_APPLE_ENABLED` in `apps/ios/project.yml` to switch `AppleSignInButton` from the Personal Team local fallback to the native `ASAuthorizationAppleIDCredential` + SHA-256 nonce flow.
