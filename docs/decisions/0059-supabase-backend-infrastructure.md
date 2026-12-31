# 0059: Supabase backend infrastructure

Date: 2026-12-25
Status: Accepted

## Context

TimeBox started with a local-first iOS client (`LocalWatchAppService` + `LocalStore`) and an initial schema (`supabase/migrations/0001_initial_schema.sql`). Since then, the app added handles, wishlist discovery and ranking, wear logs, 1-level comments with `@mentions`, follows, notifications, a U.S. value leaderboard, 1:1 collector messaging, and unlimited paid plans. The initial schema lacked tables for those features, leaked private watch cost and personal notes through a broad `watches` read policy, and had no server-side RPCs, Edge Functions, or database tests.

## Decision

Build the full Supabase backend across Postgres migrations, atomic RPCs, Deno Edge Functions, and a zero-dependency iOS HTTP boundary.

### Schema and privacy hardening (`0002_core_backend_schema.sql`)

- Revoke default `anon`/`authenticated` table grants in `public` and grant least-privilege column/table access explicitly.
- Lock `watches` and `watch_valuations` to owner-only direct reads. Public collector showcases go through `get_collector_profile(uuid)`, which projects brand, model, reference, and artwork without purchase price, notes, or individual valuations.
- Split private preferences (`user_settings`) off `profiles` and maintain `private.collection_summaries` by trigger (serialized with a per-user advisory lock) for indexed leaderboard and rank queries without exposing hidden totals.
- Guard protected columns (`profiles.feed_unlocked_at`, `profiles.invite_code`, `feed_posts.like_count`, `feed_posts.comment_count`, `notifications` metadata) with `private.is_client_role()` triggers that remain effective inside `SECURITY DEFINER` contexts.
- Enforce the Free 3-watch cap in a `BEFORE INSERT` trigger on `watches` using a per-user `pg_advisory_xact_lock`, matching ADR 0058 (Monthly and Annual paid plans are unlimited).
- Add full domain tables for `watch_catalog`, `catalog_price_history`, `wear_logs`, `feed_post_likes`, `feed_comments`, `feed_comment_likes`, `follows`, `notifications`, `message_threads` (canonical ordered participant pair), `direct_messages`, `message_reactions`, `ai_calls`, and `webhook_events`.
- Add `feed-photos` private storage bucket and publish `message_threads`, `direct_messages`, `message_reactions`, and `notifications` to `supabase_realtime`.

### Atomic domain RPCs and seed (`0003_domain_rpcs.sql`, `seed.sql`)

- Expose 18 `SECURITY DEFINER` RPCs with pinned `search_path = ''` for invite redemption, atomic Wishlist-to-Collection moves (keeping the wishlist item intact if the Free cap trips), keyset-paginated Feed (with server-enforced 3-post locked preview) and Leaderboard, collector profiles, wear logging and Feed sync, catalog search, and 1:1 messaging.
- Seed `watch_catalog` and `catalog_price_history` idempotently from the 42 app catalog watches.

### Edge Functions (`supabase/functions/`)

- `health`: database liveness and catalog count (`verify_jwt = false`).
- `me-entitlements`: authenticated plan, watch usage, 24h AI quota, and feed unlock summary.
- `create-upload-url`: validates bucket, MIME type, and per-bucket byte cap before issuing a user-scoped signed upload URL.
- `identify-watch`: validates image magic bytes, atomically reserves a per-user 24h quota slot under an advisory lock, calls OpenRouter (`deepseek/deepseek-vl2`) with timeout and OpenAI (`gpt-4o-mini`) fallback, matches `watch_catalog`, and logs cost to `ai_calls` and `events`.
- `superwall-webhook`: verifies Svix / HMAC-SHA256 signatures with a 5-minute replay window, acknowledges non-entitlement event types with 200, rejects unknown product IDs, and applies idempotency + out-of-order timestamp protection + `entitlements` upsert in one atomic SQL RPC (`apply_superwall_webhook_event`). Canceled subscriptions retain paid access through `expires_at`.
- `delete-account`: requires explicit `{"confirm":"DELETE"}`, purges all three Storage buckets for the caller, records an anonymized event, and deletes the `auth.users` row so relational data cascades.
- `retire-guest-account`: after Sign in with Apple, deletes the leftover anonymous user when the Apple session presents that guest token. See `docs/decisions/0087-retire-guest-account.md`.

### iOS boundary and CI

- Upgrade `SchemaContractTests` to parse all ordered `supabase/migrations/*.sql` files (`CREATE TABLE` and `ALTER TABLE`).
- Add `SupabaseConfiguration`, `MoneyConverter`, and `SupabaseHTTPClient` using Foundation only (no new third-party dependencies). Local-first mode stays the default until `SUPABASE_URL` and `SUPABASE_ANON_KEY` are configured.
- Add `.github/workflows/supabase-ci.yml` to run Deno checks, pgTAP RLS/domain tests, and live Edge Function HTTP tests on every PR touching `supabase/`. Scan unit tests under `_shared/scan/` and `tools/scan-lab` run in that same workflow; see `docs/decisions/0079-scan-unit-tests-in-ci.md`.

## Consequences

- Every app feature now has a verified, RLS-hardened Postgres + Edge Function backend ready for staging deployment once external secrets (Supabase project ref, OpenRouter/OpenAI keys, Superwall webhook secret, Apple/Google auth credentials) are configured.
- Watch valuations remain placeholders in `catalog_price_history` until a licensed pricing provider replaces the seed feed.
