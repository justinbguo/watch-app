-- eBay allows 5,000 searches a day. This counts ours, keeps the last ones for watches with no price,
-- shares one version's price between every scan that points to it, and keeps an old price when a refresh fails.

-- ---------------------------------------------------------------------------
-- Daily budget
-- ---------------------------------------------------------------------------

-- Change it without a deploy: update private.ebay_budget set daily_calls = 9900, refresh_calls = 8000;
create table private.ebay_budget (
  id boolean primary key default true check (id),
  -- Below eBay's 5,000, because a call can count there and not here.
  daily_calls integer not null default 4900 check (daily_calls >= 0),
  -- Past this many, only watches with no price are searched.
  refresh_calls integer not null default 4000 check (refresh_calls >= 0)
);
insert into private.ebay_budget default values;
revoke all on private.ebay_budget from public, anon, authenticated;
grant select, update on private.ebay_budget to service_role;

create table private.ebay_calls (
  day date primary key,
  calls integer not null check (calls >= 0)
);
revoke all on private.ebay_calls from public, anon, authenticated;
grant select on private.ebay_calls to service_role;

-- Counts one search and returns true, or returns false when today's share is used up.
-- eBay's own counter runs hours late, so it cannot be used for this.
create function public.take_ebay_call(p_is_refresh boolean)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_budget private.ebay_budget;
  v_limit integer;
  v_calls integer;
begin
  select * into strict v_budget from private.ebay_budget;
  v_limit := case when p_is_refresh then least(v_budget.refresh_calls, v_budget.daily_calls) else v_budget.daily_calls end;

  insert into private.ebay_calls as c (day, calls)
  -- eBay starts a new day at midnight Pacific time.
  select (now() at time zone 'America/Los_Angeles')::date, 1 where v_limit > 0
  on conflict (day) do update set calls = c.calls + 1 where c.calls < v_limit
  returning c.calls into v_calls;

  -- The count passes each number once a day, so each event is sent once a day.
  insert into public.events (name, properties)
  select level.name, jsonb_build_object('calls', v_calls::text, 'daily_calls', v_budget.daily_calls::text)
  from (values ('ebay_calls_low', v_budget.refresh_calls), ('ebay_calls_spent', v_budget.daily_calls)) as level (name, at_calls)
  where v_calls = level.at_calls;

  return v_calls is not null;
end;
$$;

revoke all on function public.take_ebay_call(boolean) from public, anon, authenticated;
grant execute on function public.take_ebay_call(boolean) to service_role;

-- ---------------------------------------------------------------------------
-- ebay_version_prices: eBay's answer for one version, whichever scan asked
-- ---------------------------------------------------------------------------

-- Holds the price we worked out, never eBay's listings.
create table public.ebay_version_prices (
  key text primary key,
  name text not null,
  -- Null when too few listings agreed.
  estimate jsonb,
  -- True when several sellers print this reference on a watch with this name.
  is_sold boolean not null,
  checked_at timestamptz not null default now()
);

alter table public.ebay_version_prices enable row level security;
revoke all on public.ebay_version_prices from public, anon, authenticated;
grant select, insert, update, delete on public.ebay_version_prices to service_role;

-- ---------------------------------------------------------------------------
-- claim_watch_price also returns the old price
-- ---------------------------------------------------------------------------

-- Returns status claimed, pending, ready, none or capped. `old_estimate` is a price past its 30 days, with its date.
-- The caller shows it when the refresh fails, is capped or is still running.
create or replace function public.claim_watch_price(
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
  v_old jsonb;
begin
  perform pg_advisory_xact_lock(hashtext('price_cap:' || p_user_id::text));
  v_capped := private.ai_calls_used_24h(p_user_id, 'price') >= p_daily_limit
    or private.is_ai_budget_spent('price');

  if not v_capped then
    insert into public.watch_online_prices as w (key, brand, name, case_material, status)
    values (p_key, p_subject ->> 'brand', p_subject ->> 'name', p_subject ->> 'case_material', 'pending')
    on conflict (key) do update
      -- The old estimate stays, so a refresh that breaks does not lose it.
      set status = 'pending', started_at = clock_timestamp()
      where (w.status = 'ready' and w.checked_at < now() - p_max_age)
         or (w.status = 'none' and w.checked_at < now() - interval '30 days')
         or (w.status = 'failed' and w.started_at < now() - interval '1 hour')
         or (w.status = 'pending' and w.started_at < now() - interval '4 minutes')
    returning w.started_at into v_started;
  end if;

  select * into v_row from public.watch_online_prices where key = p_key;
  -- Past half a year, a price says too little about today.
  if v_row.estimate is not null and v_row.checked_at >= now() - interval '180 days' then
    v_old := jsonb_build_object('priced_on', to_char(v_row.checked_at at time zone 'UTC', 'YYYY-MM-DD')) || v_row.estimate;
  end if;

  if v_started is not null then
    insert into public.ai_calls (user_id, provider, model, status, kind)
    values (p_user_id, 'openai', p_ai_model, 'pending', 'price')
    returning id into v_call_id;
    return jsonb_build_object('status', 'claimed', 'started_at', v_started, 'call_id', v_call_id, 'old_estimate', v_old);
  end if;

  return case
    when v_row.status = 'ready' and v_row.checked_at >= now() - p_max_age
      then jsonb_build_object('status', 'ready', 'estimate', v_row.estimate)
    when v_row.status = 'pending' and v_row.started_at >= now() - interval '4 minutes'
      then jsonb_build_object('status', 'pending', 'old_estimate', v_old)
    when v_capped then jsonb_build_object('status', 'capped', 'old_estimate', v_old)
    else jsonb_build_object('status', 'none', 'old_estimate', v_old)
  end;
end;
$$;
