---
name: verify-admin
description: Lint, typecheck, and test the TimeBox admin dashboard in apps/admin, and capture sample screenshots. Use when changing apps/admin, admin RPCs, or app_config.
---

# Verify the admin dashboard

The dashboard lives in `apps/admin`. It talks to local Supabase with the publishable anon key only.

From the repo root, `make setup SCOPE=admin` installs the existing dependencies and preserves `.env.local`; `make check SCOPE=admin` runs the checks below. Coordinate local backend resets with its current owner. `make check SCOPE=db` holds the shared backend lock across reset, SQL and HTTP verification; direct `verify-db.sh` calls also lock. See `docs/development.md`.

```bash
cd apps/admin
npm ci
npm run lint
npm run typecheck
npm test
```

Postgres coverage is `supabase/tests/13_admin_dashboard.sql`, run by `./supabase/scripts/verify-db.sh`.

For screenshots, start the Vite server and open `?sample=1`. Those pages must show the `Sample data` label. Do not put a service role key in `.env.local`.
