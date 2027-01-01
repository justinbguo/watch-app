# 0094: Host the admin dashboard on Grok Build

Date: 2027-01-01
Status: Accepted
Roadmap: TB-82

## Context

TB-73 shipped `apps/admin` as a local Vite dashboard. Deploy waited on a static host, Auth, and the first allowlist row. The Free watch cap in `app_config` still seeded at 3 after TB-52 raised the real Free cap to 10.

## Decision

- Host `apps/admin` on Grok Build. The repo does not name another host.
- The browser still uses only the publishable anon key. The service role key never ships to the client.
- Local `npm run dev` keeps `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. The published app reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` at runtime from `/api/config`, because Grok Build app secrets cannot use a `VITE_` prefix.
- `0027_admin_free_watch_cap_10.sql` updates `app_config.free_watch_cap` from 3 to 10 when it still holds the old seed.
- Admins stay on `public.admins`. Add a row with `insert into public.admins (user_id) values ('<auth user id>')` after that person has a `profiles` row.

## Consequences

- Sign-in still uses the TimeBox Supabase Auth email and password, then the allowlist.
- Runtime scan, price, and iOS code still ignore `app_config` until the follow-up in `docs/later.md`.
- Hosted migrations and the first admin row need access to the TimeBox Supabase project (`timebox-staging` / `timebox-app`).
