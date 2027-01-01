---
name: verify-admin
description: Lint, typecheck, and test the TimeBox admin dashboard in apps/admin, and capture sample screenshots. Use when changing apps/admin, admin RPCs, or app_config.
---

# Verify the admin dashboard

The dashboard lives in `apps/admin`. It talks to Supabase with the publishable anon key only. Local `npm run dev` reads `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. The published app reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `/api/config`.

```bash
cd apps/admin
npm ci
npm run lint
npm run typecheck
npm test
```

Postgres coverage is `supabase/tests/13_admin_dashboard.sql`, run by `./supabase/scripts/verify-db.sh`.

For screenshots, start the Vite server and open `?sample=1`. Those pages must show the `Sample data` label. Do not put a service role key in `.env.local`.
