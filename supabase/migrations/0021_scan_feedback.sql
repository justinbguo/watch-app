-- Confirmed scan answers, so weekly accuracy can be measured from real saves.

create table public.watch_scan_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  scan_id uuid not null references public.watch_scans (id) on delete cascade,
  confirmed_brand text not null,
  confirmed_model text not null,
  confirmed_reference text,
  was_corrected boolean not null,
  prepare_ms integer check (prepare_ms is null or prepare_ms >= 0),
  upload_ms integer check (upload_ms is null or upload_ms >= 0),
  id_ms integer check (id_ms is null or id_ms >= 0),
  price_ms integer check (price_ms is null or price_ms >= 0),
  created_at timestamptz not null default now(),
  unique (scan_id)
);

create index watch_scan_feedback_created_idx
  on public.watch_scan_feedback (created_at desc);

alter table public.watch_scan_feedback enable row level security;

create policy watch_scan_feedback_owner_select
  on public.watch_scan_feedback
  for select
  to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.watch_scan_feedback from public, anon, authenticated;
grant select on public.watch_scan_feedback to authenticated;
grant all on public.watch_scan_feedback to service_role;

create function public.record_scan_feedback(
  p_scan_id uuid,
  p_confirmed_brand text,
  p_confirmed_model text,
  p_confirmed_reference text default null,
  p_was_corrected boolean default false,
  p_prepare_ms integer default null,
  p_upload_ms integer default null,
  p_id_ms integer default null,
  p_price_ms integer default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_id uuid;
begin
  if v_user is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.watch_scans s where s.id = p_scan_id and s.user_id = v_user
  ) then
    raise exception 'scan not found' using errcode = 'P0002';
  end if;

  insert into public.watch_scan_feedback as f (
    user_id, scan_id, confirmed_brand, confirmed_model, confirmed_reference, was_corrected,
    prepare_ms, upload_ms, id_ms, price_ms
  ) values (
    v_user, p_scan_id,
    left(btrim(p_confirmed_brand), 120),
    left(btrim(p_confirmed_model), 120),
    nullif(left(btrim(coalesce(p_confirmed_reference, '')), 40), ''),
    coalesce(p_was_corrected, false),
    p_prepare_ms, p_upload_ms, p_id_ms, p_price_ms
  )
  on conflict (scan_id) do update set
    confirmed_brand = excluded.confirmed_brand,
    confirmed_model = excluded.confirmed_model,
    confirmed_reference = excluded.confirmed_reference,
    was_corrected = excluded.was_corrected,
    prepare_ms = excluded.prepare_ms,
    upload_ms = excluded.upload_ms,
    id_ms = excluded.id_ms,
    price_ms = excluded.price_ms
  returning f.id into v_id;

  return v_id;
end;
$$;

revoke all on function public.record_scan_feedback(uuid, text, text, text, boolean, integer, integer, integer, integer)
  from public, anon;
grant execute on function public.record_scan_feedback(uuid, text, text, text, boolean, integer, integer, integer, integer)
  to authenticated, service_role;

create view public.watch_scan_accuracy_weekly
with (security_invoker = true)
as
select
  date_trunc('week', created_at, 'UTC') as week_start,
  count(*)::integer as saves,
  count(*) filter (where was_corrected)::integer as corrections,
  round(
    (count(*) filter (where not was_corrected))::numeric / nullif(count(*), 0),
    3
  ) as accuracy
from public.watch_scan_feedback
group by 1;

revoke all on public.watch_scan_accuracy_weekly from public, anon, authenticated;
grant select on public.watch_scan_accuracy_weekly to service_role;
