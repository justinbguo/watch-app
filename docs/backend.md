# TimeBox Backend Runbook

## Layout

- `supabase/config.toml`: local Supabase ports, Auth, Storage buckets (`watch-photos`, `feed-photos`, `avatars`, `watch-artwork`), and Edge Function JWT rules.
- `supabase/migrations/0001_initial_schema.sql`: initial core tables, helper functions, and storage policies.
- `supabase/migrations/0002_core_backend_schema.sql`: privacy hardening, least-privilege grants, catalog, settings, wear logs, comments, follows, notifications, Realtime messaging, AI quotas, and webhook idempotency.
- `supabase/migrations/0003_domain_rpcs.sql`: 18 atomic domain RPCs with pinned `search_path`.
- `supabase/migrations/0004_feed_sync_invite_gate.sql`: `get_invite_gate`, `get_feed_comments`, and locked-preview comment reads.
- `supabase/migrations/0005_market_pricing.sql`: `watch_references`, `watch_price_comps`, `watch_price_daily`, trimmed-median / EMA-30 valuation, and read-only RLS.
- `supabase/migrations/0006_model_first_scan.sql`: `watch_models`, `watch_scans`, `watch_artworks`, `scan_review_queue`, model facts on `watch_references`, `estimate_watch_value`, and AI costs in dollars.
- `supabase/migrations/0007_unlisted_watches.sql`: `watch_online_prices`, private pictures in `watch_artworks`, `scan_review_open`, and `review_scanned_model`.
- `supabase/migrations/0008_ai_spending_cap.sql`: one daily cap on AI spending, and WebP pictures.
- `supabase/migrations/0009_picked_references.sql`: `watch_scans.chosen_reference` and `add_known_reference`.
- `supabase/migrations/0010_ebay_call_budget.sql`: `take_ebay_call`, `ebay_version_prices`, and old prices from `claim_watch_price`.
- `supabase/migrations/0011_price_reports.sql`: `watch_online_prices.report` and `ebay_version_prices.dial_color`.
- `supabase/migrations/0012_scan_watch_memory.sql`: per-collector unlisted scan picture and last price.
- `supabase/migrations/0013_scan_limit_settings.sql`: daily scan limits in `private.ai_limit_settings`.
- `supabase/migrations/0014_web_lookup.sql`: monthly Google Vision lookup cap.
- `supabase/migrations/0015_scan_lookup_and_quota_fixes.sql`: lookup quota, scan-limit fallbacks, and events insert RLS.
- `supabase/migrations/0016_gated_lookup_and_second_look.sql`: gated photo search and vendor failover.
- `supabase/migrations/0017_live_messaging.sql`: participant-only messaging RLS, blocked-thread hiding, report target checks, `get_thread_messages`, and Realtime on `message_threads`.
- `supabase/migrations/0018_admin_dashboard.sql`: `admins`, `app_config`, `app_config_audit`, and admin RPCs for the internal dashboard.
- `supabase/migrations/0019_candidate_match_and_price_groups.sql`: `match_watch_candidates`, `price_group_id`, and `distinguishing_traits`.
- `supabase/migrations/0020_daily_price_counts.sql`: daily estimates also return `sample_count` and `confidence`.
- `supabase/migrations/0021_scan_feedback.sql`: `watch_scan_feedback`, `record_scan_feedback`, and `watch_scan_accuracy_weekly`.
- `supabase/migrations/0022_watch_model_fun_fact.sql`: optional curated `watch_models.fun_fact`.
- `supabase/migrations/0023_free_watch_cap_10.sql`: Free owned-watch cap rises from 3 to 10 in `private.enforce_watch_limit` and `get_my_entitlement_summary`.
- `supabase/migrations/0024_lifetime_plan.sql`: `entitlements.plan` accepts `lifetime`.
- `supabase/migrations/0025_collection_value_reveal.sql`: one-time `collection_value_revealed_at` and `reveal_collection_value()`.
- `supabase/migrations/0026_paid_feed_unlock.sql`: paid Monthly, Annual, and Lifetime collectors pass `feed_is_unlocked`, and `get_collector_profile` returns `is_paid`.
- `supabase/seed.sql`: idempotent seed for `watch_catalog`, 13-month `catalog_price_history`, and bundled market prices.
- `supabase/functions/`: Deno 2 Edge Functions (`health`, `me-entitlements`, `create-upload-url`, `identify-watch`, `watch-artwork`, `superwall-webhook`, `delete-account`, `retire-guest-account`, `watch-price`, `ebay-account-deletion`) and `_shared/` modules.
- `supabase/tests/`: pgTAP security penetration and domain workflow tests.
- `supabase/scripts/`: `verify-db.sh`, `verify-functions.sh`, `deploy-staging.sh`, `model-seed.ts`, and `ai-standin.py`.
- `.github/workflows/supabase-ci.yml` pins Supabase CLI `3.8.0` and retries `supabase start` once if the local stack fails to bind its ports.

## Local verification

```bash
make backend-start
make check SCOPE=backend
make check SCOPE=db
```

The database scope resets **local** data, replays the seed, and runs SQL and HTTP checks under one shared lock. Coordinate with the backend owner first; use these wrappers across worktrees. Live performance scripts acquire the backend lock before the simulator lock. See `docs/development.md`.

`verify-functions.sh` starts `ai-standin.py`, a fake OpenAI, so it needs no key and spends nothing. `LOCAL_AI_STANDIN_URL` points the functions at it. The setting does nothing on a hosted project, whose `SUPABASE_URL` is https.

To test on a second stack, copy `supabase/` to a folder that Docker can mount, change `project_id` and the ports in its `config.toml`, and run the scripts from that copy. `verify-db.sh` takes `SUPABASE_DB_CONTAINER`.

## Watch scan

See `docs/decisions/0065-model-first-scan.md` for the decision and `supabase/functions/_shared/scan/types.ts` for the request and response types.

`identify-watch` reserves a daily scan, reads traits with one AI model, matches them to `watch_models`, and returns identity, artwork state and facts with `estimate: null`. Pricing happens only through an explicit paid `watch-price` request, which checks the daily cache before listings. See `docs/decisions/0085-daily-price-first-and-owner-multipliers.md`.

With `GOOGLE_VISION_API_KEY` set, a JPEG, PNG or WebP photo up to 7 MB goes to Google Cloud Vision Web Detection only after the first read, and only when `lookupGate` finds the name unsure or the matched model's priced versions more than 10% apart. When the pages confirm a listed model, the scan answers from that read. Otherwise the AI reads the photo again with the page titles, after `reserve_ai_second_look` takes a daily-cap slot of kind `look`. A name counts only when one page contains all of its words. The AI's confidence score is not used to decide. `reserve_web_lookup` allows 1,000 searches a calendar month (`web_lookup_month` in `private.ai_limit_settings`). Searches and second looks count toward the daily cap and never use up a scan. The `ai_call` event holds `name_confidence`, `final_confidence` and `lookup` (`skipped`, `capped`, `failed`, `no_pages`, `confirmed`, `kept` or `replaced`). No key means no photo goes to Google. See `docs/decisions/0077-photo-search-for-unsure-names.md` and `docs/decisions/0080-gated-photo-search-and-cross-vendor-fallback.md`.

- A failed AI call gives the scan back. Only `ok` calls and `pending` calls under 5 minutes old count against the limit.
- `estimate_watch_value` takes the median of the latest `watch_price_daily` values. It tries references that fit the metal and dial, then the metal, then the whole model. It returns null when it has no price. The payload also carries `sample_count` and `confidence` from the daily rows.
- After a `choose` answer, artwork generation records the picked model. Pricing waits for the collector’s explicit paid request.
- An `unlisted` model is counted in `scan_review_queue`, and its picture is private. See Unlisted watches.

`watch-artwork` draws one picture per look and shares it with everyone. A picture of an unlisted watch belongs to its scan instead.

- `claim_watch_artwork` lets one caller draw. Others get `pending` and ask again. A claim older than 4 minutes can be taken over.
- A look gets 3 tries. A refused key, empty balance or rate limit does not use one.
- A shared picture can only show a model that the scan matched.
- The scan photo is kept at `watch-photos/<user id>/scans/` only while a picture may be drawn from it. It is deleted after the picture is ready, after the last failure, or after a day.
- Both functions delete up to 20 old photos per call. Schedule a daily call too, so quiet days are covered: `POST /functions/v1/watch-artwork` with the service role key and `{"action":"sweep"}`.

`ai_calls.cost_usd` is null when the provider may have billed a failed call without saying how much.

To change the model list, edit `_shared/scan/models.ts`. Copy the two `GENERATED watch_models` marker lines into a new migration and run `deno run --allow-read --allow-write supabase/scripts/model-seed.ts --write <migration>`. Then point the check in `verify-db.sh` at that file.

## Unlisted watches and online prices

See `docs/decisions/0066-unlisted-watches-and-online-prices.md`.

`watch-price` takes a scan id and returns `ready`, `pending` or `none`. With `reference`, it answers for that version: our own price, then one found in the last 30 days, then eBay listings (when `EBAY_CLIENT_ID` and `EBAY_CLIENT_SECRET` are set), then a web search. With no `reference`, or no price for it, the answer is estimated from similar watches, with basis `model`: eBay listings for the version the AI guesses, else for the metal and dial, else for the model, else our own estimate, else a web search. A typed reference is saved in `watch_scans.chosen_reference`, and `add_known_reference` puts it on the shared list once 3 sellers print it on that model. No photo is sent to eBay. `AI_SCAN_MODEL` reads the photo, and `AI_SCAN_FALLBACK_MODEL` steps in when it fails. The default fallback is `google/gemini-4-hydrogen` on OpenRouter, so `OPENROUTER_API_KEY` is required unless the fallback is overridden to an OpenAI model. A model id with a `/` goes to OpenRouter. See `docs/decisions/0072-one-reader-and-a-hidden-version-guess.md`. `AI_PRICE_MODEL` and `AI_PRICE_DAILY_LIMIT` change the model and the daily limit per person. A free eBay-only lookup counts as a fifth of a paid one. See `docs/decisions/0078-guessed-versions-and-caseback-reading.md`.

All AI calls share one daily cap, $10 by default, in `private.ai_budget`. At the cap, scans answer 503 `scans_paused`, and new pictures and price searches wait for the next UTC day. See `docs/decisions/0067-ai-spending-cap.md`.

eBay allows 5,000 searches a day. `take_ebay_call` counts each one before it is sent and stops at 4,900. Past 4,000, only watches with no price are searched. Both numbers are in `private.ebay_budget`, the count is in `private.ebay_calls`, and the day starts at midnight Pacific time. `ebay_calls_low` and `ebay_calls_spent` events mark the two limits. `ebay_version_prices` shares one version's price between scans. A price eBay cannot refresh is still served for 180 days, with `priced_on`. See `docs/decisions/0073-fewer-ebay-calls.md`.

`watch-price` also returns `report`: what the photo said, each search, and each listing with the reason it was left out. The dial color is part of the search and of the saved price. `has_other_colors` marks a price that needed other colors. The saved report never holds eBay listings, so they come back only from the search that found them. See `docs/decisions/0074-color-in-prices-and-a-price-report.md`.

`scan_watch_memory` (`0012_scan_watch_memory.sql`) keeps each collector's own unlisted names: the private picture and the last price for the dial color. It is written by `watch-artwork` and `watch-price`, and read by `identify-watch`, so a rescan can reuse the picture even after the watch is deleted. The remembered price is not returned by identification. It is never shared, and account deletion removes it. Prices are still shared by brand, name, metal and dial, as before.

Scan limits live in `private.ai_limit_settings` (`0013_scan_limit_settings.sql`): 5 a day for free accounts and 50 for paid, counted over 24 hours. `deploy-staging.sh` raises the free limit to 500 on staging only, through `supabase/scripts/staging-scan-limit.sql`. Production keeps 5.

To review names that scans could not place, run this in the SQL editor:

```sql
select * from scan_review_open limit 20;
select review_scanned_model('Timex', 'T80', true);   -- adds it to watch_models
select review_scanned_model('Timex', 'T8O', false);  -- rejects it
```

A price search adds a name by itself when enough sellers use it, and writes a `watch_model_added` event. The rest wait here. See `docs/decisions/0068-new-watches-join-the-list.md`.

Look the watch up before you approve it. Scans use the new name at once. Add it to `_shared/scan/models.ts` too, so a fresh database has it.

## iOS sync

`CloudSync` syncs `watches`, `watch_valuations`, `wear_logs`, `wishlist_items`, `profiles`, and `user_settings` over PostgREST. It uses `updated_at` as the row version, so keep the `set_updated_at` triggers. Deleting a watch cascades to its wear logs. See `docs/decisions/0061-offline-first-cloud-sync.md` and `docs/decisions/0088-wear-log-cloud-sync.md`.

After Sign in with Apple, `retire-guest-account` deletes the leftover anonymous user once the Apple session presents that guest's access token. Guest rows, including a public leaderboard profile, cascade away. See `docs/decisions/0087-retire-guest-account.md`.

`FeedSync` pulls `get_invite_gate`, `get_feed`, and `get_feed_comments`, then pushes posts, likes, comments, follows, reports, and blocks. Wrist shots upload through `create-upload-url` into `feed-photos`. See `docs/decisions/0063-social-feed-sync-uploads-and-referrals.md`.

`LiveMessagingStore` reads and writes collector threads through the messaging RPCs and refreshes from Realtime. See `docs/decisions/0093-live-ios-messaging.md`.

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
- `message_threads`, `direct_messages`, and `message_reactions` are readable only by the two participants, and only while neither has blocked the other. Clients send and react through RPCs.
- Public collector profiles run through `get_collector_profile(uuid)` and never expose watch cost, individual valuations, or private notes.
- `entitlements`, `ai_calls`, `webhook_events`, and `private.collection_summaries` cannot be written by `anon` or `authenticated`.
- `watch_references` and `watch_price_daily` are read-only for `anon` and `authenticated`. `watch_price_comps` stays `service_role` only.
- `watch_scans` is owner-only. The owner can change `chosen_model_id` and `chosen_reference_id` and nothing else. Account deletion removes the rows and the photos.
- `watch_artworks`, `watch_online_prices`, `ebay_version_prices`, `scan_review_queue` and `scan_review_open` are `service_role` only. The `watch-artwork` bucket is public to read, and only `service_role` can write it. Shared pictures have no owner and survive account deletion. Private ones are in `watch-photos` under their owner and do not.
- A price search takes its name from a stored scan, never from the request, and quotes it as data.
- `SupabaseConfiguration` refuses `service_role` JWTs and `sb_secret_` keys on iOS.
- `admins`, `app_config`, and `app_config_audit` have no `anon` or `authenticated` table grants. Dashboard reads go through admin-checked RPCs. `apps/admin` uses only the publishable anon key.

## Admin dashboard

See `docs/decisions/0082-admin-dashboard.md`. Local:

```bash
supabase start
# Sign up a local Auth user, then allowlist them:
# insert into public.admins (user_id) values ('<user id>');
cp apps/admin/.env.example apps/admin/.env.local
# Set VITE_SUPABASE_ANON_KEY from `supabase status` (anon / publishable key only)
cd apps/admin && npm install && npm run dev
```

Do not deploy this dashboard or point it at a hosted project until Auth redirect URLs, the first admin row, and a static host are chosen. Runtime still ignores `app_config` until the follow-up in `docs/later.md`.

## Staging deployment checklist

1. Create `.env.staging` (gitignored) with `SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD` (optional if saved in CLI), `OPENAI_API_KEY` (scans, pictures and prices), `EBAY_CLIENT_ID` and `EBAY_CLIENT_SECRET` (listings), `EBAY_VERIFICATION_TOKEN`, `OPENROUTER_API_KEY` (required for the default Gemini fallback, and whenever a scan model has a `/`), `GOOGLE_VISION_API_KEY` (optional, turns on photo search), and `SUPERWALL_WEBHOOK_SECRET`.
2. Run `./supabase/scripts/deploy-staging.sh` (links project, pushes migrations, seeds catalog idempotently, checks for the OpenAI and eBay keys, sets secrets, removes AI settings that are not in the env file so the server defaults apply, deploys all 10 functions, and verifies `/functions/v1/health`).
   On a new project, also turn on `Allow anonymous sign-ins` under Authentication. It is off by default, and nobody can scan without it.
3. Schedule the daily photo sweep described under Watch scan.
4. Configure Superwall webhook URL to `https://<project-ref>.supabase.co/functions/v1/superwall-webhook`.
5. Enable Sign in with Apple in Supabase Auth dashboard.
6. Copy `apps/ios/Secrets.xcconfig.example` to the gitignored `apps/ios/Secrets.xcconfig`, then set the server URL and public anon key there. Debug builds include it through `Configuration/Debug.xcconfig` and embed the resolved settings in Info.plist. Rebuild in Xcode; Profile → Settings → Tester controls shows the selected server. Release and test runs do not inherit this local connection.
7. When a paid Apple Developer team is configured, add the Sign in with Apple capability (`WatchApp.entitlements`) and define `SIGN_IN_WITH_APPLE_ENABLED` in `apps/ios/project.yml` to switch `AppleSignInButton` from the Personal Team local fallback to the native `ASAuthorizationAppleIDCredential` + SHA-256 nonce flow.


### Paired photo identification

`identify-watch` accepts optional `caseback_image_base64` and `caseback_ocr_text` alongside the front photo for older-client compatibility; the current iOS photo flow requires both. Both images are validated before quota reservation, and both reach each reader invocation. A corroborated complete catalog reference returns as `observed_reference`; the client uses it as `watch-price.reference` only after paid pricing is requested. The back image and raw back OCR are transient and are not written to Storage, scan rows or analytics. See decision 0096.


## Paid scan pricing

`watch-price` calls `get_my_entitlement_summary` through the authenticated user client before reading the scan or a cached price. The RPC computes `watch_limit: null` only for effective paid access (including active trials and canceled plans still within their access period); Free/expired access receives 403 and entitlement lookup failure receives 500. No price cache, report, external listing request or AI pricing call runs before this check. Identification no longer reads an estimate for the response. Artwork remains available independently. No schema migration is required. See decision 0097.


Integrated scan/catalog contracts (decision 0105): local migrations 0027–0030 match timebox-staging's scan evidence, `browse_watch_models`, restricted scan logs and failed-photo retention. `identify-watch` supports paired initial photos and bounded follow-up questions, typed answers and back photos; both initial and follow-up responses have `estimate: null`. `watch-price` checks effective paid access before reading cached values or invoking providers, and carries rare-complication evidence through matching without broad model fallback. Staging function deployment is limited to `identify-watch`, `watch-price`, and `watch-artwork`; it needs no schema push when versions already match. `scan-log.sh` reads private diagnostics through the authorized local/server tooling; clients never receive privileged keys.


Scan stories (0108): `identify-watch` and final follow-up responses prefer curated `watch_models.fun_fact`. The existing structured reader can supply an optional short fact, bound to its original brand/model and accepted only for a confident, consistent read matching the final identity. This generated fallback is not independently verified history. Invalid, promotional, oversized, uncertain and mismatched stories are dropped; no extra AI call, schema migration or vendor is involved. Existing AI cost logs include the extra output tokens. The client has a small exact-model curated fallback for older responses.

## Shared scan facts

Migration 0031 adds server-only `watch_fact_cache`; no Swift table model is needed. `identify-watch` returns its resolved text through the existing `fun_fact` field for initial and follow-up scans. Cache entries distinguish curated, reader and generated origins, record model/call/timestamp provenance, and cover catalog and unlisted identities. `claim_watch_fact` deduplicates fallback calls, reserves kind `fact` in the shared AI budget, and enforces 20 fallback calls per user/day. Generation sends maker/model text only and times out after four seconds; unknown facts remain absent. Fresh facts last 180 days, failures six hours, interrupted claims 30 seconds. The T80 curated seed links Timex's published history. See decision 0109 for precedence, lease rules and test coverage.

Migration 0032 aligns the admin dashboard’s pending/unknown fact-cost estimate with the spending cap (USD 0.005); actual billed costs still take priority.
