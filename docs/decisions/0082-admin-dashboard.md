# 0082: Admin dashboard for spend, metrics, and settings

Status: accepted for v1, December 31, 2026. TB-73.

## Why

AI spend, scan outcomes, and eBay quota live in Postgres, but nobody can see them without SQL. Caps and limits are split across private tables, function defaults, and environment keys.

## Decision

- `apps/admin` is a Vite + React dashboard. It uses the publishable anon key and a signed-in session. The service role key never ships to the browser.
- `public.admins` is the allowlist. Aggregate reads and config writes go through `SECURITY DEFINER` RPCs that call `private.require_admin()`. A non-admin or anonymous caller gets `42501` and no rows.
- `public.app_config` stores public and private keys as JSON, with description, `updated_by`, and `updated_at`. `public.app_config_audit` records who changed a key, when, and the old and new values.
- The migration seeded the values that were hardcoded then: Free watch cap 3, daily scans 5 / 50, AI spend cap $10 with a $5 alert, photo search off, Feed invite count 3, eBay daily stop 4,900. `0027_admin_free_watch_cap_10.sql` raises the stored Free cap to 10.
- v1 does **not** rewire `identify-watch`, `watch-price`, or the iOS app to read `app_config`. Those files are in flight on other PRs. Runtime still uses `private.ai_budget`, `private.ai_limit_settings`, `private.ebay_budget`, `private.enforce_watch_limit`, invite-count 3, and `GOOGLE_VISION_API_KEY`.
- Push notifications are a placeholder. Sending waits on TB-24 and APNs.
- Trial starts show **not tracked yet** unless `events.trial_started` exists on the server. Analytics events stay on device today.

## Follow-up

Wire runtime readers to `app_config` after the scan stack lands. See `docs/later.md`. Hosting is `docs/decisions/0094-admin-dashboard-host.md`.
