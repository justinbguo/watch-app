-- Watches we do not list: prices found online, a picture only the owner sees,
-- and a way to turn a queued name into a model.

-- ---------------------------------------------------------------------------
-- watch_online_prices: one price per brand, name and metal, shared by everyone
-- ---------------------------------------------------------------------------

create table public.watch_online_prices (
  key text primary key,
  brand text not null,
  name text not null,
  case_material text not null,
  -- none: the search worked, but too few listings agreed. failed: the search broke.
  status text not null check (status in ('pending', 'ready', 'none', 'failed')),
  estimate jsonb,
  -- Every listing that passed the checks, so a price can be explained later.
  listings jsonb not null default '[]',
  cost_usd numeric(12, 6) check (cost_usd >= 0),
  -- Also the claim's token: only the holder of the latest start may finish the row.
  started_at timestamptz not null default now(),
  checked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint watch_online_prices_ready_has_price_chk check (status <> 'ready' or estimate is not null)
);

create trigger watch_online_prices_set_updated_at
before update on public.watch_online_prices
for each row execute function public.set_updated_at();

alter table public.watch_online_prices enable row level security;
revoke all on public.watch_online_prices from public, anon, authenticated;
grant select, insert, update, delete on public.watch_online_prices to service_role;

alter table public.ai_calls drop constraint ai_calls_kind_check;
alter table public.ai_calls
  add constraint ai_calls_kind_check check (kind in ('scan', 'artwork', 'price'));

-- Returns status claimed, pending, ready, none or capped. The caller searches only on 'claimed'.
-- 'none' is asked again after a week, because listings come and go. A broken search waits an hour.
create function public.claim_watch_price(
  p_user_id uuid,
  p_key text,
  p_subject jsonb,
  p_ai_model text,
  p_daily_limit integer,
  p_max_age interval default interval '30 days'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.watch_online_prices;
  v_started timestamptz;
  v_call_id uuid;
  v_capped boolean;
begin
  perform pg_advisory_xact_lock(hashtext('price_cap:' || p_user_id::text));
  v_capped := private.ai_calls_used_24h(p_user_id, 'price') >= p_daily_limit;

  if not v_capped then
    insert into public.watch_online_prices as w (key, brand, name, case_material, status)
    values (p_key, p_subject ->> 'brand', p_subject ->> 'name', p_subject ->> 'case_material', 'pending')
    on conflict (key) do update
      -- The old estimate stays, so a refresh that breaks does not lose it.
      set status = 'pending', started_at = clock_timestamp()
      where (w.status = 'ready' and w.checked_at < now() - p_max_age)
         or (w.status = 'none' and w.checked_at < now() - interval '7 days')
         or (w.status = 'failed' and w.started_at < now() - interval '1 hour')
         or (w.status = 'pending' and w.started_at < now() - interval '4 minutes')
    returning w.started_at into v_started;
  end if;

  if v_started is not null then
    insert into public.ai_calls (user_id, provider, model, status, kind)
    values (p_user_id, 'openai', p_ai_model, 'pending', 'price')
    returning id into v_call_id;
    return jsonb_build_object('status', 'claimed', 'started_at', v_started, 'call_id', v_call_id);
  end if;

  select * into v_row from public.watch_online_prices where key = p_key;
  return case
    when v_row.status = 'ready' and v_row.checked_at >= now() - p_max_age
      then jsonb_build_object('status', 'ready', 'estimate', v_row.estimate)
    when v_row.status = 'pending' and v_row.started_at >= now() - interval '4 minutes'
      then jsonb_build_object('status', 'pending')
    when v_capped then jsonb_build_object('status', 'capped')
    else jsonb_build_object('status', 'none')
  end;
end;
$$;

revoke all on function public.claim_watch_price(uuid, text, jsonb, text, integer, interval) from public, anon, authenticated;
grant execute on function public.claim_watch_price(uuid, text, jsonb, text, integer, interval) to service_role;

-- ---------------------------------------------------------------------------
-- watch_artworks: a picture belongs to a model, or to one scan of an unlisted watch
-- ---------------------------------------------------------------------------

alter table public.watch_artworks
  alter column model_id drop not null,
  add column scan_id uuid unique references public.watch_scans (id) on delete cascade,
  add constraint watch_artworks_one_owner_chk check ((model_id is null) <> (scan_id is null));

create or replace function public.claim_watch_artwork(
  p_user_id uuid,
  p_key text,
  p_look jsonb,
  p_ai_model text,
  p_daily_limit integer,
  p_stale_after interval default interval '4 minutes'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.watch_artworks;
  v_attempt smallint;
  v_call_id uuid;
  v_capped boolean;
begin
  perform pg_advisory_xact_lock(hashtext('artwork_cap:' || p_user_id::text));
  v_capped := private.ai_calls_used_24h(p_user_id, 'artwork') >= p_daily_limit;

  if not v_capped then
    insert into public.watch_artworks as a (
      key, model_id, scan_id, dial_color, case_material, bezel_type, strap_type, status, attempts
    )
    values (
      p_key, p_look ->> 'model_id', (p_look ->> 'scan_id')::uuid, p_look ->> 'dial_color',
      p_look ->> 'case_material', p_look ->> 'bezel_type', p_look ->> 'strap_type', 'pending', 1
    )
    on conflict (key) do update
      set status = 'pending',
          attempts = a.attempts + 1,
          started_at = now(),
          error_code = null
      where a.attempts < 3
        and (a.status = 'failed' or (a.status = 'pending' and a.started_at < now() - p_stale_after))
    returning a.attempts into v_attempt;
  end if;

  if v_attempt is not null then
    insert into public.ai_calls (user_id, provider, model, status, kind)
    values (p_user_id, 'openai', p_ai_model, 'pending', 'artwork')
    returning id into v_call_id;
    return jsonb_build_object('status', 'claimed', 'attempt', v_attempt, 'call_id', v_call_id);
  end if;

  select * into v_row from public.watch_artworks where key = p_key for update;
  if v_row.status = 'ready' then
    return jsonb_build_object('status', 'ready', 'storage_path', v_row.storage_path);
  end if;
  if v_row.status = 'pending' and v_row.started_at >= now() - p_stale_after then
    return jsonb_build_object('status', 'pending');
  end if;
  if v_row.attempts >= 3 then
    update public.watch_artworks set status = 'failed' where key = p_key and status <> 'failed';
    return jsonb_build_object('status', 'failed');
  end if;
  -- Not capped here means another caller took or released the row a moment ago: ask again.
  return jsonb_build_object('status', case when v_capped then 'capped' else 'pending' end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Review: "T80", "T-80" and "t 80" are one name
-- ---------------------------------------------------------------------------

create function private.name_key(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select regexp_replace(lower(p_text), '[^[:alnum:]]+', '', 'g');
$$;

create view public.scan_review_open
with (security_invoker = true)
as
select
  (array_agg(q.brand order by q.seen_count desc, q.name))[1] as brand,
  (array_agg(q.name order by q.seen_count desc, q.name))[1] as name,
  sum(q.seen_count)::integer as seen_count,
  array_agg(q.name order by q.seen_count desc, q.name) as spellings,
  max(q.last_seen_at) as last_seen_at
from public.scan_review_queue q
where q.status = 'open'
group by private.name_key(q.brand), private.name_key(q.name)
order by 3 desc, 5 desc;

revoke all on public.scan_review_open from public, anon, authenticated;
grant select on public.scan_review_open to service_role;
grant usage on schema private to service_role;
grant execute on function private.name_key(text) to service_role;

-- Adds a queued name to the list, or rejects it. Scans use the list as soon as this returns.
-- Old private pictures stay private: their owners never agreed to share them.
create function public.review_scanned_model(
  p_brand text,
  p_name text,
  p_approve boolean,
  p_model_name text default null,
  p_aliases text[] default '{}',
  p_rank smallint default 1
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := coalesce(p_model_name, p_name);
  v_brand text;
  v_id text;
begin
  update public.scan_review_queue
  set status = case when p_approve then 'added' else 'rejected' end
  where status = 'open'
    and private.name_key(brand) = private.name_key(p_brand)
    and private.name_key(name) = private.name_key(p_name);
  if not found then
    raise exception 'No open name % % in the queue', p_brand, p_name using errcode = 'P0002';
  end if;
  if not p_approve then return null; end if;

  -- Our spelling of the brand wins over the scan's.
  select m.brand into v_brand from public.watch_models m
  where private.name_key(m.brand) = private.name_key(p_brand) limit 1;
  v_brand := coalesce(v_brand, p_brand);
  v_id := trim(both '-' from regexp_replace(lower(v_brand || '-' || v_name), '[^a-z0-9]+', '-', 'g'));
  insert into public.watch_models (id, brand, name, aliases, rank)
  values (v_id, v_brand, v_name, p_aliases, p_rank);
  return v_id;
end;
$$;

revoke all on function public.review_scanned_model(text, text, boolean, text, text[], smallint) from public, anon, authenticated;
grant execute on function public.review_scanned_model(text, text, boolean, text, text[], smallint) to service_role;
