-- TB-73 v1: admin-only dashboard reads, public/private app_config, and an audit log.
-- identify-watch, watch-price, and the iOS app still use the current hardcoded and
-- private-table values. Wiring them to app_config is a follow-up.

-- ---------------------------------------------------------------------------
-- admins: allowlist. No client grants; RPCs check this table.
-- ---------------------------------------------------------------------------

create table public.admins (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  note text
);

alter table public.admins enable row level security;
revoke all on table public.admins from public, anon, authenticated;
grant select, insert, update, delete on table public.admins to service_role;

-- ---------------------------------------------------------------------------
-- app_config: seeded with today's hardcoded runtime values
-- ---------------------------------------------------------------------------

create table public.app_config (
  key text primary key,
  value jsonb not null,
  visibility text not null check (visibility in ('public', 'private')),
  description text not null,
  updated_by uuid references public.profiles (id) on delete set null,
  updated_at timestamptz not null default now()
);

alter table public.app_config enable row level security;
revoke all on table public.app_config from public, anon, authenticated;
grant select, insert, update, delete on table public.app_config to service_role;

create table public.app_config_audit (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  changed_by uuid references public.profiles (id) on delete set null,
  changed_at timestamptz not null default now(),
  old_value jsonb,
  new_value jsonb not null
);

create index app_config_audit_changed_at_idx on public.app_config_audit (changed_at desc);
create index app_config_audit_key_idx on public.app_config_audit (key, changed_at desc);

alter table public.app_config_audit enable row level security;
revoke all on table public.app_config_audit from public, anon, authenticated;
grant select, insert, update, delete on table public.app_config_audit to service_role;

insert into public.app_config (key, value, visibility, description) values
  (
    'free_watch_cap',
    '3'::jsonb,
    'public',
    'Owned watches a Free plan may keep. Paid plans have no cap. Matches private.enforce_watch_limit.'
  ),
  (
    'daily_scan_limit',
    '{"free": 5, "paid": 50}'::jsonb,
    'public',
    'Photo scans per person over 24 hours. Matches private.ai_limit_settings scan_free and scan_paid.'
  ),
  (
    'ai_spend_cap',
    '{"daily_usd": 10, "alert_usd": 5}'::jsonb,
    'private',
    'Shared daily AI spend cap and alert, in USD. Matches private.ai_budget. Days start at midnight UTC.'
  ),
  (
    'photo_search_enabled',
    'false'::jsonb,
    'private',
    'Whether Google photo search may run. Today this is on only when GOOGLE_VISION_API_KEY is set. Production stays off until the privacy policy names Google.'
  ),
  (
    'feed_invite_count',
    '3'::jsonb,
    'public',
    'Accepted invites that unlock the Feed. Matches redeem_invite_code and feed_is_unlocked.'
  ),
  (
    'ebay_daily_stop',
    '4900'::jsonb,
    'private',
    'eBay searches TimeBox will send in one Pacific day before stopping. Matches private.ebay_budget.daily_calls.'
  );

-- ---------------------------------------------------------------------------
-- Admin checks
-- ---------------------------------------------------------------------------

create function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.admins a
    where a.user_id = (select auth.uid())
  );
$$;

revoke all on function private.is_admin() from public, anon, authenticated;

create function private.require_admin()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'not_admin'
      using errcode = '42501';
  end if;
end;
$$;

revoke all on function private.require_admin() from public, anon, authenticated;

create function private.ai_call_cost_usd(p_kind text, p_cost numeric)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select coalesce(
    p_cost,
    case p_kind
      when 'scan' then 0.005
      when 'artwork' then 0.02
      when 'price' then 0.06
      when 'lookup' then 0.0035
      when 'look' then 0.005
      else 0
    end
  );
$$;

revoke all on function private.ai_call_cost_usd(text, numeric) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Session probe: signed-in users may ask whether they are an admin.
-- Non-admins get false, never a row from admins.
-- ---------------------------------------------------------------------------

create function public.admin_session()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'not_authenticated'
      using errcode = '42501';
  end if;
  return jsonb_build_object('is_admin', private.is_admin());
end;
$$;

revoke all on function public.admin_session() from public, anon;
grant execute on function public.admin_session() to authenticated;

-- ---------------------------------------------------------------------------
-- Aggregate reads
-- ---------------------------------------------------------------------------

create function public.admin_ai_spend(p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_days integer := greatest(1, least(coalesce(p_days, 30), 366));
  v_today date := (now() at time zone 'UTC')::date;
  v_from date := (date_trunc('month', now() at time zone 'UTC'))::date;
  v_budget private.ai_budget;
  v_spent_today numeric;
  v_usual jsonb := '{"scan": 0.005, "artwork": 0.02, "price": 0.06, "lookup": 0.0035, "look": 0.005}';
begin
  perform private.require_admin();
  select * into strict v_budget from private.ai_budget;

  select coalesce(sum(private.ai_call_cost_usd(kind, cost_usd)), 0)
    into v_spent_today
  from public.ai_calls
  where created_at >= date_trunc('day', now(), 'UTC')
    and status <> 'quota_exceeded';

  return jsonb_build_object(
    'today', jsonb_build_object(
      'day', v_today,
      'spent_usd', round(v_spent_today, 6),
      'cap_usd', v_budget.daily_usd,
      'alert_usd', v_budget.alert_usd,
      'paused', v_spent_today >= v_budget.daily_usd,
      'alerted', v_spent_today >= v_budget.alert_usd
    ),
    'daily', coalesce((
      select jsonb_agg(row_to_json(d)::jsonb order by d.day, d.provider, d.model)
      from (
        select
          (created_at at time zone 'UTC')::date as day,
          provider,
          model,
          kind,
          count(*)::integer as calls,
          round(sum(private.ai_call_cost_usd(kind, cost_usd)), 6) as cost_usd
        from public.ai_calls
        where created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
          and status <> 'quota_exceeded'
        group by 1, 2, 3, 4
      ) d
    ), '[]'::jsonb),
    'monthly', coalesce((
      select jsonb_agg(row_to_json(m)::jsonb order by m.month, m.provider, m.model)
      from (
        select
          to_char(date_trunc('month', created_at at time zone 'UTC'), 'YYYY-MM') as month,
          provider,
          model,
          kind,
          count(*)::integer as calls,
          round(sum(private.ai_call_cost_usd(kind, cost_usd)), 6) as cost_usd
        from public.ai_calls
        where created_at >= (v_from - interval '11 months')
          and status <> 'quota_exceeded'
        group by 1, 2, 3, 4
      ) m
    ), '[]'::jsonb),
    'per_scan', (
      select jsonb_build_object(
        'scans', count(*)::integer,
        'cost_usd', round(coalesce(sum(private.ai_call_cost_usd(kind, cost_usd)), 0), 6),
        'avg_usd', case
          when count(*) = 0 then null
          else round(sum(private.ai_call_cost_usd(kind, cost_usd)) / count(*), 6)
        end
      )
      from public.ai_calls
      where kind = 'scan'
        and created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
        and status <> 'quota_exceeded'
    ),
    'events', coalesce((
      select jsonb_agg(row_to_json(e)::jsonb order by e.created_at desc)
      from (
        select id, name, properties, created_at
        from public.events
        where name in ('ai_spend_alert', 'ai_spend_paused')
        order by created_at desc
        limit 100
      ) e
    ), '[]'::jsonb),
    'usual_usd', v_usual
  );
end;
$$;

revoke all on function public.admin_ai_spend(integer) from public, anon;
grant execute on function public.admin_ai_spend(integer) to authenticated;

create function public.admin_metrics(p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_days integer := greatest(1, least(coalesce(p_days, 30), 366));
  v_today date := (now() at time zone 'UTC')::date;
  v_ebay_day date := (now() at time zone 'America/Los_Angeles')::date;
  v_ebay_budget private.ebay_budget;
  v_ebay_calls integer;
  v_trial_events integer;
  v_trialing integer;
begin
  perform private.require_admin();
  select * into strict v_ebay_budget from private.ebay_budget;
  select coalesce(calls, 0) into v_ebay_calls
  from private.ebay_calls
  where day = v_ebay_day;
  v_ebay_calls := coalesce(v_ebay_calls, 0);

  select count(*)::integer into v_trial_events
  from public.events
  where name = 'trial_started';

  select count(*)::integer into v_trialing
  from public.entitlements
  where status = 'trialing'
     or trial_ends_at is not null;

  return jsonb_build_object(
    'scans_per_day', coalesce((
      select jsonb_agg(row_to_json(s)::jsonb order by s.day)
      from (
        select (created_at at time zone 'UTC')::date as day, count(*)::integer as scans
        from public.watch_scans
        where created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
        group by 1
      ) s
    ), '[]'::jsonb),
    'scan_funnel', (
      select jsonb_build_object(
        'sure', count(*) filter (where match ->> 'kind' = 'sure'),
        'choose', count(*) filter (where match ->> 'kind' = 'choose'),
        'unlisted', count(*) filter (where match ->> 'kind' = 'unlisted'),
        'unknown', count(*) filter (where match ->> 'kind' = 'unknown'),
        'other', count(*) filter (
          where coalesce(match ->> 'kind', '') not in ('sure', 'choose', 'unlisted', 'unknown')
        ),
        'total', count(*)
      )
      from public.watch_scans
      where created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
    ),
    'latency', (
      select jsonb_build_object(
        'recorded', count(*) filter (where latency_ms > 0),
        'avg_ms', round(avg(latency_ms) filter (where latency_ms > 0)),
        'p50_ms', percentile_cont(0.5) within group (order by latency_ms) filter (where latency_ms > 0),
        'p95_ms', percentile_cont(0.95) within group (order by latency_ms) filter (where latency_ms > 0)
      )
      from public.ai_calls
      where kind = 'scan'
        and created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
        and status <> 'quota_exceeded'
    ),
    'ebay', jsonb_build_object(
      'day', v_ebay_day,
      'timezone', 'America/Los_Angeles',
      'calls', v_ebay_calls,
      'stop', v_ebay_budget.daily_calls,
      'refresh_stop', v_ebay_budget.refresh_calls
    ),
    'signups_per_day', coalesce((
      select jsonb_agg(row_to_json(p)::jsonb order by p.day)
      from (
        select (created_at at time zone 'UTC')::date as day, count(*)::integer as signups
        from public.profiles
        where created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
        group by 1
      ) p
    ), '[]'::jsonb),
    'trial_starts', case
      when v_trial_events > 0 then jsonb_build_object(
        'tracked', true,
        'source', 'events.trial_started',
        'total', v_trial_events,
        'per_day', coalesce((
          select jsonb_agg(row_to_json(t)::jsonb order by t.day)
          from (
            select (created_at at time zone 'UTC')::date as day, count(*)::integer as starts
            from public.events
            where name = 'trial_started'
              and created_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
            group by 1
          ) t
        ), '[]'::jsonb)
      )
      when v_trialing > 0 then jsonb_build_object(
        'tracked', true,
        'source', 'entitlements',
        'note', 'Trial start events are not stored on the server. This is the count of accounts that currently have a trial end date or trialing status.',
        'accounts_with_trial', v_trialing
      )
      else jsonb_build_object(
        'tracked', false,
        'reason', 'not tracked yet'
      )
    end,
    'feed_unlocks_per_day', coalesce((
      select jsonb_agg(row_to_json(f)::jsonb order by f.day)
      from (
        select (feed_unlocked_at at time zone 'UTC')::date as day, count(*)::integer as unlocks
        from public.profiles
        where feed_unlocked_at is not null
          and feed_unlocked_at >= (v_today - (v_days - 1))::timestamp at time zone 'UTC'
        group by 1
      ) f
    ), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.admin_metrics(integer) from public, anon;
grant execute on function public.admin_metrics(integer) to authenticated;

create function public.admin_list_config()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return coalesce((
    select jsonb_agg(row_to_json(c)::jsonb order by c.key)
    from (
      select key, value, visibility, description, updated_by, updated_at
      from public.app_config
    ) c
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_list_config() from public, anon;
grant execute on function public.admin_list_config() to authenticated;

create function public.admin_config_audit(p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := greatest(1, least(coalesce(p_limit, 50), 200));
begin
  perform private.require_admin();
  return coalesce((
    select jsonb_agg(row_to_json(a)::jsonb order by a.changed_at desc)
    from (
      select id, key, changed_by, changed_at, old_value, new_value
      from public.app_config_audit
      order by changed_at desc
      limit v_limit
    ) a
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_config_audit(integer) from public, anon;
grant execute on function public.admin_config_audit(integer) to authenticated;

create function public.admin_update_config(p_key text, p_value jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_row public.app_config;
begin
  perform private.require_admin();

  if p_key is null or p_value is null then
    raise exception 'invalid_config'
      using errcode = '22023';
  end if;

  select value into v_old
  from public.app_config
  where key = p_key
  for update;

  if not found then
    raise exception 'unknown_config_key'
      using errcode = '22023';
  end if;

  -- Keep the JSON type stable so a later wiring pass can trust the shape.
  if jsonb_typeof(p_value) is distinct from jsonb_typeof(v_old) then
    raise exception 'config_type_mismatch'
      using errcode = '22023';
  end if;

  update public.app_config
  set value = p_value,
      updated_by = (select auth.uid()),
      updated_at = now()
  where key = p_key
  returning * into v_row;

  insert into public.app_config_audit (key, changed_by, old_value, new_value)
  values (p_key, (select auth.uid()), v_old, p_value);

  return jsonb_build_object(
    'key', v_row.key,
    'value', v_row.value,
    'visibility', v_row.visibility,
    'description', v_row.description,
    'updated_by', v_row.updated_by,
    'updated_at', v_row.updated_at
  );
end;
$$;

revoke all on function public.admin_update_config(text, jsonb) from public, anon;
grant execute on function public.admin_update_config(text, jsonb) to authenticated;

-- Public keys only. The iOS app does not call this yet.
create function public.get_public_app_config()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    jsonb_object_agg(key, value),
    '{}'::jsonb
  )
  from public.app_config
  where visibility = 'public';
$$;

revoke all on function public.get_public_app_config() from public, anon;
grant execute on function public.get_public_app_config() to authenticated;
