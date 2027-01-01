-- What each step of a scan saw and decided. For us only: the app never reads it.

create table public.scan_log (
  id bigint generated always as identity primary key,
  -- No foreign key: a scan that fails before it is saved still needs its steps.
  scan_id uuid,
  request_id text not null,
  user_id uuid not null references public.profiles (id) on delete cascade,
  function_name text not null,
  step text not null,
  status text not null check (status in ('ok', 'skipped', 'failed')),
  latency_ms integer check (latency_ms >= 0),
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index scan_log_scan_idx on public.scan_log (scan_id, id);
create index scan_log_created_idx on public.scan_log (created_at desc);
create index scan_log_user_idx on public.scan_log (user_id);

-- No policies, so row security refuses every client.
alter table public.scan_log enable row level security;
revoke all on public.scan_log from public, anon, authenticated, service_role;
-- Delete is for the 30-day cleanup.
grant select, insert, delete on public.scan_log to service_role;
