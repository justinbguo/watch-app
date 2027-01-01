-- Align the admin dashboard Free watch cap with TB-52 / 0023.
-- Leave a value an admin already changed. Runtime still reads
-- private.enforce_watch_limit until app_config wiring lands.

update public.app_config
set
  value = '10'::jsonb,
  description = 'Owned watches a Free plan may keep. Paid plans have no cap. Matches private.enforce_watch_limit.',
  updated_at = now()
where key = 'free_watch_cap'
  and value = '3'::jsonb;
