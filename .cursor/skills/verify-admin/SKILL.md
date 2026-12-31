---
name: verify-admin
description: Lint, typecheck, and test the TimeBox admin dashboard in apps/admin, and capture sample screenshots. Use when changing apps/admin, admin RPCs, or app_config.
---

# Verify the admin dashboard

The dashboard lives in `apps/admin`. It talks to local Supabase with the publishable anon key only.

```bash
cd apps/admin
npm ci
npm run lint
npm run typecheck
npm test
```

Postgres coverage is `supabase/tests/12_admin_dashboard.sql`, run by `./supabase/scripts/verify-db.sh`.

For screenshots, start the Vite server and open `?sample=1`. Those pages must show the `Sample data` label. Do not put a service role key in `.env.local`.
