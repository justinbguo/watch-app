-- Keep pending/unknown fact costs in the admin report aligned with the shared spending cap.
create or replace function private.ai_call_cost_usd(p_kind text, p_cost numeric)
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
      when 'fact' then 0.005
      else 0
    end
  );
$$;


create or replace function public.admin_ai_spend(p_days integer default 30)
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
  v_usual jsonb := '{"scan": 0.005, "artwork": 0.02, "price": 0.06, "lookup": 0.0035, "look": 0.005, "fact": 0.005}';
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
