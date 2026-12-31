# TimeBox admin

Private dashboard for AI spend, scan metrics, and runtime settings.

## Local

```bash
supabase start
# Create a user in local Auth, then:
# insert into public.admins (user_id) values ('<auth user id>');
cp apps/admin/.env.example apps/admin/.env.local
# Fill VITE_SUPABASE_ANON_KEY from `supabase status`
cd apps/admin
npm install
npm run dev
```

Open the URL Vite prints. Sample screens: `?sample=1`.

Never put `SUPABASE_SERVICE_ROLE_KEY` in this app.
