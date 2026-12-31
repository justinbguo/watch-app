-- Photo search runs only after the first read, and only when the name is unsure
-- or sibling versions differ in value by more than 10%. A second AI read reserves
-- its own spend-cap row (kind `look`) so it cannot slip past the daily cap.
-- A second look never uses up a person's scan quota.

alter table public.ai_calls drop constraint ai_calls_kind_check;
alter table public.ai_calls
  add constraint ai_calls_kind_check check (kind in ('scan', 'artwork', 'price', 'lookup', 'look'));

-- Same as 0014, plus the usual price of a second look.
create or replace function private.is_ai_budget_spent(p_kind text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day timestamptz := date_trunc('day', now(), 'UTC');
  v_usual jsonb := '{"scan": 0.005, "artwork": 0.02, "price": 0.06, "lookup": 0.0035, "look": 0.005}';
  v_budget private.ai_budget;
  v_spent numeric;
begin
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

-- The id of the new ai_calls row, or null when today's budget is used up.
create function public.reserve_ai_second_look(p_user_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_call_id uuid;
begin
  if private.is_ai_budget_spent('look') then
    return null;
  end if;

  insert into public.ai_calls (user_id, provider, model, status, kind)
  values (p_user_id, 'pending', 'second-look', 'pending', 'look')
  returning id into v_call_id;
  return v_call_id;
end;
$$;

revoke all on function public.reserve_ai_second_look(uuid) from public, anon, authenticated;
grant execute on function public.reserve_ai_second_look(uuid) to service_role;

-- Latest smoothed price of each version of one model. Used to decide whether a
-- sure name is still value-ambiguous.
create function public.latest_model_reference_values(p_model_id text)
returns table (reference_id text, value_usd numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select distinct on (d.reference_id) d.reference_id, d.smoothed_usd
  from public.watch_references r
  join public.watch_price_daily d on d.reference_id = r.id
  where r.model_id = p_model_id
  order by d.reference_id, d.priced_on desc;
$$;

revoke all on function public.latest_model_reference_values(text) from public, anon, authenticated;
grant execute on function public.latest_model_reference_values(text) to service_role;
