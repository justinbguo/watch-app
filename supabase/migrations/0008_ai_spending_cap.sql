-- One spending cap for everyone, on top of the limits per person: new accounts are free to make.
-- Also: "no price" is searched again after 30 days instead of 7, and pictures may be WebP.

-- Change the cap without a deploy: update private.ai_budget set daily_usd = 20;
create table private.ai_budget (
  id boolean primary key default true check (id),
  daily_usd numeric(10, 2) not null default 10 check (daily_usd >= 0),
  alert_usd numeric(10, 2) not null default 5 check (alert_usd >= 0)
);
insert into private.ai_budget default values;
revoke all on private.ai_budget from public, anon, authenticated;
grant select, update on private.ai_budget to service_role;

-- A call that is still running has an unknown cost, not a cost of 0.
alter table public.ai_calls alter column cost_usd drop default;

create index ai_calls_created_idx on public.ai_calls (created_at desc);

-- True when one more call of this kind would pass today's cap. Days start at midnight UTC.
-- A call with no known cost yet counts at the high end of its usual price, so calls in flight can't slip past.
create function private.is_ai_budget_spent(p_kind text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day timestamptz := date_trunc('day', now(), 'UTC');
  v_usual jsonb := '{"scan": 0.005, "artwork": 0.02, "price": 0.06}';
  v_budget private.ai_budget;
  v_spent numeric;
begin
  -- Two people must not both take the last cents.
  perform pg_advisory_xact_lock(hashtext('ai_budget'));
  select * into strict v_budget from private.ai_budget;
  select coalesce(sum(coalesce(cost_usd, (v_usual ->> kind)::numeric)), 0) into v_spent
  from public.ai_calls
  where created_at >= v_day and status <> 'quota_exceeded';

  insert into public.events (name, properties)
  select level.name, jsonb_build_object('spent_usd', round(v_spent, 2)::text, 'cap_usd', v_budget.daily_usd::text)
  from (values
    ('ai_spend_alert', v_spent >= v_budget.alert_usd),
    ('ai_spend_paused', v_spent + (v_usual ->> p_kind)::numeric > v_budget.daily_usd)
  ) as level (name, is_reached)
  where level.is_reached
    and not exists (select 1 from public.events e where e.name = level.name and e.created_at >= v_day);

  return v_spent + (v_usual ->> p_kind)::numeric > v_budget.daily_usd;
end;
$$;

revoke all on function private.is_ai_budget_spent(text) from public, anon, authenticated;

create or replace function public.reserve_ai_scan_slot(
  p_user_id uuid,
  p_provider text,
  p_model text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limit integer := case when private.has_paid_entitlement(p_user_id) then 50 else 5 end;
  v_used integer;
  v_call_id uuid;
begin
  perform pg_advisory_xact_lock(hashtext('ai_quota:' || p_user_id::text));
  v_used := private.ai_calls_used_24h(p_user_id, 'scan');

  if v_used >= v_limit then
    insert into public.ai_calls (user_id, provider, model, status, error_code)
    values (p_user_id, 'quota', 'none', 'quota_exceeded', 'rate_limited');

    return jsonb_build_object(
      'allowed', false,
      'limit_24h', v_limit,
      'remaining_24h', 0
    );
  end if;

  if private.is_ai_budget_spent('scan') then
    return jsonb_build_object('allowed', false, 'reason', 'budget', 'limit_24h', v_limit);
  end if;

  insert into public.ai_calls (user_id, provider, model, status)
  values (p_user_id, p_provider, p_model, 'pending')
  returning id into v_call_id;

  return jsonb_build_object(
    'allowed', true,
    'call_id', v_call_id,
    'limit_24h', v_limit,
    'remaining_24h', greatest(0, v_limit - v_used - 1)
  );
end;
$$;

-- Returns status claimed, pending, ready, none or capped. A 'none' waits 30 days: each new try costs about $0.06.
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
  v_capped := private.ai_calls_used_24h(p_user_id, 'artwork') >= p_daily_limit
    or private.is_ai_budget_spent('artwork');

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

update storage.buckets set allowed_mime_types = array['image/webp', 'image/png'] where id = 'watch-artwork';
