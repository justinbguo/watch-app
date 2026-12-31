-- Reverse image search (Google Cloud Vision) for photos the AI cannot name with confidence.
-- Google gives 1,000 searches a month for free, so the cap starts there. Raise it without a deploy:
-- update private.ai_limit_settings set value = 5000 where name = 'web_lookup_month';

insert into private.ai_limit_settings (name, value) values ('web_lookup_month', 1000);

alter table public.ai_calls drop constraint ai_calls_kind_check;
alter table public.ai_calls
  add constraint ai_calls_kind_check check (kind in ('scan', 'artwork', 'price', 'lookup'));

-- Same as 0008, plus the usual price of a lookup.
create or replace function private.is_ai_budget_spent(p_kind text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day timestamptz := date_trunc('day', now(), 'UTC');
  v_usual jsonb := '{"scan": 0.005, "artwork": 0.02, "price": 0.06, "lookup": 0.0035}';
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

-- The id of the new ai_calls row, or null when this month's searches or today's budget are used up.
create function public.reserve_web_lookup(p_user_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_call_id uuid;
begin
  -- The budget check also locks, so two people never both take the last search.
  if private.is_ai_budget_spent('lookup') then
    return null;
  end if;
  if (
    select count(*) from public.ai_calls
    where kind = 'lookup' and created_at >= date_trunc('month', now(), 'UTC')
  ) >= (select value from private.ai_limit_settings where name = 'web_lookup_month') then
    return null;
  end if;

  insert into public.ai_calls (user_id, provider, model, status, kind)
  values (p_user_id, 'google', 'web-detection', 'pending', 'lookup')
  returning id into v_call_id;
  return v_call_id;
end;
$$;

revoke all on function public.reserve_web_lookup(uuid) from public, anon, authenticated;
grant execute on function public.reserve_web_lookup(uuid) to service_role;
