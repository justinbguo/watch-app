-- Daily prices stay the first source. Estimates also carry how many comps sat behind them.

create or replace function public.estimate_watch_value(
  p_model_id text,
  p_dial_color text default 'unknown',
  p_case_material text default 'unknown',
  p_reference_id text default null
)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with latest as (
    select
      d.smoothed_usd as value,
      least(coalesce(d.p25_usd, d.smoothed_usd), d.smoothed_usd) as low,
      greatest(coalesce(d.p75_usd, d.smoothed_usd), d.smoothed_usd) as high,
      d.comp_count_30d as sample_count,
      d.confidence as confidence,
      case
        when p_reference_id is not null then 0
        when p_case_material <> 'unknown' and r.case_material <> p_case_material then 2
        when p_dial_color <> 'unknown' and r.dial_color <> p_dial_color then 1
        else 0
      end as distance
    from public.watch_references r
    cross join lateral (
      select p.smoothed_usd, p.p25_usd, p.p75_usd, p.comp_count_30d, p.confidence
      from public.watch_price_daily p
      where p.reference_id = r.id
      order by p.priced_on desc
      limit 1
    ) d
    where d.smoothed_usd > 0
      and r.model_id = p_model_id
      and (p_reference_id is null or r.id = p_reference_id)
  )
  select case when count(*) = 0 then null else jsonb_build_object(
    'value_cents', round(percentile_cont(0.5) within group (order by value)::numeric * 100)::bigint,
    'low_cents', round(percentile_cont(0.25) within group (order by low)::numeric * 100)::bigint,
    'high_cents', round(percentile_cont(0.75) within group (order by high)::numeric * 100)::bigint,
    'currency_code', 'USD',
    'basis', case when p_reference_id is null then 'model' else 'reference' end,
    'sample_count', coalesce(sum(sample_count), 0)::integer,
    'confidence', round(avg(confidence)::numeric, 3)
  ) end
  from latest
  where distance = (select min(distance) from latest);
$$;
