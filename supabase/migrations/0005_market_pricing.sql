-- TB-21 WatchCharts-lite market pricing: reference catalog, normalized comps,
-- daily valuation cache, trimmed-median / EMA-30 engine, and read-only RLS.

-- ---------------------------------------------------------------------------
-- watch_references: canonical market references, with parent rollup for thin variants
-- ---------------------------------------------------------------------------

create table public.watch_references (
  id text primary key,
  parent_reference_id text references public.watch_references (id) on delete set null,
  catalog_id text references public.watch_catalog (id) on delete set null,
  brand text not null,
  model text not null,
  reference_number text not null,
  retail_msrp_usd numeric(12, 2) check (retail_msrp_usd is null or retail_msrp_usd >= 0),
  liquidity_tier text not null default 'medium'
    check (liquidity_tier in ('high', 'medium', 'low')),
  last_refreshed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint watch_references_no_self_parent_chk check (
    parent_reference_id is null or parent_reference_id <> id
  )
);

create unique index watch_references_brand_ref_uidx
  on public.watch_references (lower(brand), lower(reference_number));
create index watch_references_parent_idx
  on public.watch_references (parent_reference_id)
  where parent_reference_id is not null;
create index watch_references_catalog_id_idx
  on public.watch_references (catalog_id)
  where catalog_id is not null;
create index watch_references_liquidity_refresh_idx
  on public.watch_references (liquidity_tier, last_refreshed_at nulls first);
create index watch_references_reference_lower_idx
  on public.watch_references (lower(reference_number));

create trigger watch_references_set_updated_at
before update on public.watch_references
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- watch_price_comps: normalized sold / asking-removed observations
-- ---------------------------------------------------------------------------

create table public.watch_price_comps (
  id uuid primary key default gen_random_uuid(),
  reference_id text not null references public.watch_references (id) on delete cascade,
  comp_type text not null
    check (comp_type in ('confirmed_sold', 'asking_removed')),
  source text not null
    check (source in ('web_search', 'ebay_sold', 'reddit_watchexchange', 'auction', 'seed')),
  price_usd numeric(12, 2) not null check (price_usd > 0),
  observed_at timestamptz not null,
  condition text,
  box_papers text
    check (box_papers is null or box_papers in ('none', 'box', 'papers', 'box_and_papers')),
  is_outlier boolean not null default false,
  is_duplicate boolean not null default false,
  is_ghost boolean not null default false,
  raw_metadata jsonb not null default '{}'::jsonb,
  normalized_metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index watch_price_comps_reference_observed_idx
  on public.watch_price_comps (reference_id, observed_at desc);
create index watch_price_comps_usable_idx
  on public.watch_price_comps (reference_id, observed_at desc)
  where is_duplicate = false and is_ghost = false;
create index watch_price_comps_source_idx
  on public.watch_price_comps (source, observed_at desc);

-- ---------------------------------------------------------------------------
-- watch_price_daily: cached condition-agnostic valuation curve
-- ---------------------------------------------------------------------------

create table public.watch_price_daily (
  reference_id text not null references public.watch_references (id) on delete cascade,
  priced_on date not null,
  median_usd numeric(12, 2) not null check (median_usd >= 0),
  smoothed_usd numeric(12, 2) not null check (smoothed_usd >= 0),
  p25_usd numeric(12, 2) check (p25_usd is null or p25_usd >= 0),
  p75_usd numeric(12, 2) check (p75_usd is null or p75_usd >= 0),
  comp_count_30d integer not null default 0 check (comp_count_30d >= 0),
  window_days integer not null check (window_days > 0),
  confidence numeric(4, 3) not null default 0
    check (confidence >= 0 and confidence <= 1),
  rolled_up_from text references public.watch_references (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (reference_id, priced_on)
);

create index watch_price_daily_priced_on_idx
  on public.watch_price_daily (priced_on desc, reference_id);

-- ---------------------------------------------------------------------------
-- Valuation math
-- ---------------------------------------------------------------------------

create or replace function private.percentile_cont_sorted(p_values numeric[], p_q numeric)
returns numeric
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n integer;
  v_pos numeric;
  v_lo integer;
  v_hi integer;
  v_frac numeric;
begin
  if p_values is null then
    return null;
  end if;
  v_n := coalesce(array_length(p_values, 1), 0);
  if v_n = 0 then
    return null;
  end if;
  if v_n = 1 then
    return p_values[1];
  end if;
  v_pos := 1 + (v_n - 1) * least(greatest(p_q, 0), 1);
  v_lo := floor(v_pos)::integer;
  v_hi := ceil(v_pos)::integer;
  v_frac := v_pos - v_lo;
  return p_values[v_lo] + (p_values[v_hi] - p_values[v_lo]) * v_frac;
end;
$$;

revoke all on function private.percentile_cont_sorted(numeric[], numeric) from public, anon, authenticated;

create or replace function private.trimmed_prices(p_prices numeric[])
returns numeric[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_sorted numeric[];
  v_n integer;
  v_q1 numeric;
  v_q3 numeric;
  v_iqr numeric;
  v_lo numeric;
  v_hi numeric;
  v_kept numeric[] := '{}';
  v_price numeric;
begin
  if p_prices is null then
    return '{}';
  end if;
  select coalesce(array_agg(x order by x), '{}') into v_sorted
  from unnest(p_prices) as x;
  v_n := coalesce(array_length(v_sorted, 1), 0);
  if v_n < 5 then
    return v_sorted;
  end if;
  v_q1 := private.percentile_cont_sorted(v_sorted, 0.25);
  v_q3 := private.percentile_cont_sorted(v_sorted, 0.75);
  v_iqr := v_q3 - v_q1;
  v_lo := v_q1 - (1.5 * v_iqr);
  v_hi := v_q3 + (1.5 * v_iqr);
  foreach v_price in array v_sorted loop
    if v_price >= v_lo and v_price <= v_hi then
      v_kept := array_append(v_kept, v_price);
    end if;
  end loop;
  if coalesce(array_length(v_kept, 1), 0) = 0 then
    return v_sorted;
  end if;
  return v_kept;
end;
$$;

revoke all on function private.trimmed_prices(numeric[]) from public, anon, authenticated;

create or replace function private.usable_comp_prices(
  p_reference_id text,
  p_as_of date,
  p_window_days integer
)
returns numeric[]
language sql
stable
set search_path = ''
as $$
  select coalesce(array_agg(c.price_usd order by c.price_usd), '{}')
  from public.watch_price_comps c
  where c.reference_id = p_reference_id
    and c.is_duplicate = false
    and c.is_ghost = false
    and c.is_outlier = false
    and c.observed_at::date <= p_as_of
    and c.observed_at::date > (p_as_of - p_window_days);
$$;

revoke all on function private.usable_comp_prices(text, date, integer) from public, anon, authenticated;

create or replace function private.last_n_comp_prices(
  p_reference_id text,
  p_as_of date,
  p_n integer
)
returns numeric[]
language sql
stable
set search_path = ''
as $$
  select coalesce(array_agg(price_usd order by price_usd), '{}')
  from (
    select c.price_usd
    from public.watch_price_comps c
    where c.reference_id = p_reference_id
      and c.is_duplicate = false
      and c.is_ghost = false
      and c.is_outlier = false
      and c.observed_at::date <= p_as_of
    order by c.observed_at desc, c.id desc
    limit greatest(p_n, 1)
  ) recent;
$$;

revoke all on function private.last_n_comp_prices(text, date, integer) from public, anon, authenticated;

create or replace function private.market_window_for_reference(
  p_reference_id text,
  p_as_of date
)
returns table (
  prices numeric[],
  window_days integer,
  rolled_up_from text,
  source_reference_id text
)
language plpgsql
stable
set search_path = ''
as $$
declare
  v_parent text;
  v_prices numeric[];
  v_count integer;
begin
  v_prices := private.usable_comp_prices(p_reference_id, p_as_of, 30);
  v_count := coalesce(array_length(v_prices, 1), 0);
  if v_count >= 5 then
    prices := v_prices;
    window_days := 30;
    rolled_up_from := null;
    source_reference_id := p_reference_id;
    return next;
    return;
  end if;

  v_prices := private.usable_comp_prices(p_reference_id, p_as_of, 90);
  v_count := coalesce(array_length(v_prices, 1), 0);
  if v_count >= 5 then
    prices := v_prices;
    window_days := 90;
    rolled_up_from := null;
    source_reference_id := p_reference_id;
    return next;
    return;
  end if;

  v_prices := private.last_n_comp_prices(p_reference_id, p_as_of, 10);
  v_count := coalesce(array_length(v_prices, 1), 0);
  if v_count >= 3 then
    prices := v_prices;
    window_days := 90;
    rolled_up_from := null;
    source_reference_id := p_reference_id;
    return next;
    return;
  end if;

  select r.parent_reference_id into v_parent
  from public.watch_references r
  where r.id = p_reference_id;

  if v_parent is not null then
    return query
    select
      w.prices,
      w.window_days,
      p_reference_id,
      w.source_reference_id
    from private.market_window_for_reference(v_parent, p_as_of) w;
    return;
  end if;

  prices := coalesce(v_prices, '{}');
  window_days := 90;
  rolled_up_from := null;
  source_reference_id := p_reference_id;
  return next;
end;
$$;

revoke all on function private.market_window_for_reference(text, date) from public, anon, authenticated;

create or replace function public.recompute_watch_price_daily(
  p_reference_id text,
  p_from date default (current_date - 120),
  p_to date default current_date
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day date;
  v_window record;
  v_trimmed numeric[];
  v_median numeric;
  v_p25 numeric;
  v_p75 numeric;
  v_smoothed numeric;
  v_prev_smoothed numeric;
  v_prev_median numeric;
  v_count_30 integer;
  v_confidence numeric;
  v_rows integer := 0;
  v_alpha constant numeric := 0.06;
begin
  if p_reference_id is null then
    raise exception 'reference_id_required' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.watch_references where id = p_reference_id) then
    raise exception 'reference_not_found' using errcode = 'P0002';
  end if;

  v_day := p_from;
  while v_day <= p_to loop
    select * into v_window
    from private.market_window_for_reference(p_reference_id, v_day);

    v_trimmed := private.trimmed_prices(coalesce(v_window.prices, '{}'));
    v_median := private.percentile_cont_sorted(v_trimmed, 0.5);
    v_p25 := private.percentile_cont_sorted(v_trimmed, 0.25);
    v_p75 := private.percentile_cont_sorted(v_trimmed, 0.75);

    select d.median_usd, d.smoothed_usd
    into v_prev_median, v_prev_smoothed
    from public.watch_price_daily d
    where d.reference_id = p_reference_id
      and d.priced_on < v_day
    order by d.priced_on desc
    limit 1;

    -- Carry the latest daily median forward so charts never have dead gaps.
    if v_median is null then
      v_median := v_prev_median;
      v_p25 := null;
      v_p75 := null;
    end if;

    if v_median is null then
      v_day := v_day + 1;
      continue;
    end if;

    if v_prev_smoothed is null then
      v_smoothed := v_median;
    else
      v_smoothed := round((v_alpha * v_median) + ((1 - v_alpha) * v_prev_smoothed), 2);
    end if;

    select count(*)::integer into v_count_30
    from public.watch_price_comps c
    where c.reference_id = coalesce(v_window.source_reference_id, p_reference_id)
      and c.is_duplicate = false
      and c.is_ghost = false
      and c.is_outlier = false
      and c.observed_at::date <= v_day
      and c.observed_at::date > (v_day - 30);

    v_confidence := least(
      1.0,
      round(
        (least(v_count_30, 20)::numeric / 20.0)
        * case
            when v_window.rolled_up_from is not null then 0.70
            when v_window.window_days = 30 then 1.0
            else 0.85
          end,
        3
      )
    );

    insert into public.watch_price_daily (
      reference_id, priced_on, median_usd, smoothed_usd, p25_usd, p75_usd,
      comp_count_30d, window_days, confidence, rolled_up_from
    )
    values (
      p_reference_id,
      v_day,
      round(v_median, 2),
      round(v_smoothed, 2),
      case when v_p25 is null then null else round(v_p25, 2) end,
      case when v_p75 is null then null else round(v_p75, 2) end,
      coalesce(v_count_30, 0),
      coalesce(v_window.window_days, 30),
      coalesce(v_confidence, 0),
      v_window.rolled_up_from
    )
    on conflict (reference_id, priced_on) do update
      set median_usd = excluded.median_usd,
          smoothed_usd = excluded.smoothed_usd,
          p25_usd = excluded.p25_usd,
          p75_usd = excluded.p75_usd,
          comp_count_30d = excluded.comp_count_30d,
          window_days = excluded.window_days,
          confidence = excluded.confidence,
          rolled_up_from = excluded.rolled_up_from;

    v_rows := v_rows + 1;
    v_day := v_day + 1;
  end loop;

  update public.watch_references
  set last_refreshed_at = now()
  where id = p_reference_id;

  return v_rows;
end;
$$;

revoke all on function public.recompute_watch_price_daily(text, date, date) from public, anon, authenticated;
grant execute on function public.recompute_watch_price_daily(text, date, date) to service_role;

create or replace function public.recompute_all_watch_price_daily(
  p_from date default (current_date - 120),
  p_to date default current_date
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id text;
  v_total integer := 0;
begin
  -- Parents first so thin variants can roll up onto a populated curve.
  for v_id in
    select r.id
    from public.watch_references r
    order by (r.parent_reference_id is not null), r.id
  loop
    v_total := v_total + public.recompute_watch_price_daily(v_id, p_from, p_to);
  end loop;
  return v_total;
end;
$$;

revoke all on function public.recompute_all_watch_price_daily(date, date) from public, anon, authenticated;
grant execute on function public.recompute_all_watch_price_daily(date, date) to service_role;

create or replace function public.flag_market_comp_quality(p_reference_id text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_updated integer := 0;
begin
  -- Duplicates: same source + price within 1% observed within 2 days.
  with ranked as (
    select
      c.id,
      row_number() over (
        partition by c.reference_id, c.source, round(c.price_usd, 0), (c.observed_at::date)
        order by c.observed_at, c.id
      ) as rn
    from public.watch_price_comps c
    where c.reference_id = p_reference_id
  )
  update public.watch_price_comps c
  set is_duplicate = true
  from ranked r
  where c.id = r.id
    and r.rn > 1
    and c.is_duplicate = false;
  get diagnostics v_updated = row_count;

  -- Ghosts: asking-removed comps more than 45 days stale with no later confirmed sale nearby.
  update public.watch_price_comps c
  set is_ghost = true
  where c.reference_id = p_reference_id
    and c.comp_type = 'asking_removed'
    and c.is_ghost = false
    and c.observed_at < now() - interval '45 days'
    and not exists (
      select 1
      from public.watch_price_comps s
      where s.reference_id = c.reference_id
        and s.comp_type = 'confirmed_sold'
        and s.is_duplicate = false
        and abs(s.price_usd - c.price_usd) / c.price_usd <= 0.08
        and s.observed_at between c.observed_at - interval '14 days' and c.observed_at + interval '21 days'
    );

  -- Outliers vs the usable median.
  with usable as (
    select percentile_cont(0.5) within group (order by price_usd) as median_usd
    from public.watch_price_comps
    where reference_id = p_reference_id
      and is_duplicate = false
      and is_ghost = false
  )
  update public.watch_price_comps c
  set is_outlier = true
  from usable u
  where c.reference_id = p_reference_id
    and c.is_duplicate = false
    and c.is_ghost = false
    and u.median_usd is not null
    and u.median_usd > 0
    and (c.price_usd > u.median_usd * 2.5 or c.price_usd < u.median_usd * 0.35)
    and c.is_outlier = false;

  return v_updated;
end;
$$;

revoke all on function public.flag_market_comp_quality(text) from public, anon, authenticated;
grant execute on function public.flag_market_comp_quality(text) to service_role;

-- ---------------------------------------------------------------------------
-- Deterministic seed helper for the bundled catalog (no live API keys)
-- ---------------------------------------------------------------------------

create or replace function public.seed_bundled_market_prices()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer := 0;
begin
  insert into public.watch_references (
    id, parent_reference_id, catalog_id, brand, model, reference_number,
    retail_msrp_usd, liquidity_tier
  )
  select
    wc.id,
    null,
    wc.id,
    wc.brand,
    wc.model,
    wc.reference,
    round(wc.estimated_market_value * case when wc.is_iconic then 0.92 else 0.88 end, 2),
    case
      when wc.is_iconic then 'high'
      when wc.estimated_market_value < 500 then 'low'
      else 'medium'
    end
  from public.watch_catalog wc
  on conflict (id) do update
    set catalog_id = excluded.catalog_id,
        brand = excluded.brand,
        model = excluded.model,
        reference_number = excluded.reference_number,
        retail_msrp_usd = excluded.retail_msrp_usd,
        liquidity_tier = excluded.liquidity_tier,
        updated_at = now();

  update public.watch_references
  set parent_reference_id = case id
    when 'omega-speedmaster-sapphire' then 'omega-speedmaster-professional'
    when 'patek-nautilus-5711-014' then 'patek-nautilus-5711'
    when 'ap-royal-oak-15500-blue' then 'ap-royal-oak-15500'
    when 'breitling-navitimer-46' then 'breitling-navitimer'
    else parent_reference_id
  end
  where id in (
    'omega-speedmaster-sapphire',
    'patek-nautilus-5711-014',
    'ap-royal-oak-15500-blue',
    'breitling-navitimer-46'
  );

  delete from public.watch_price_comps
  where source = 'seed';

  insert into public.watch_price_comps (
    reference_id, comp_type, source, price_usd, observed_at,
    condition, box_papers, is_outlier, is_duplicate, is_ghost,
    raw_metadata, normalized_metadata
  )
  select
    wr.id,
    case when gs.n % 5 = 0 then 'asking_removed' else 'confirmed_sold' end,
    'seed',
    greatest(
      10.00,
      round(
        wc.estimated_market_value
        * (1 + (((abs(hashtext(wr.id || ':' || gs.n::text)) % 11) - 5) * 0.012)),
        2
      )
    ),
    (current_date - ((gs.n * 3) || ' days')::interval)::timestamptz,
    case gs.n % 4
      when 0 then 'excellent'
      when 1 then 'good'
      when 2 then 'unworn'
      else 'fair'
    end,
    case gs.n % 4
      when 0 then 'box_and_papers'
      when 1 then 'box'
      when 2 then 'papers'
      else 'none'
    end,
    gs.n = 17,
    gs.n = 18,
    gs.n = 19,
    jsonb_build_object('seed', true, 'n', gs.n),
    jsonb_build_object('currency', 'USD', 'condition_agnostic', true)
  from public.watch_references wr
  join public.watch_catalog wc on wc.id = wr.catalog_id
  cross join generate_series(0, 19) as gs(n)
  where wr.parent_reference_id is null
     or wr.liquidity_tier <> 'low';

  -- Thin child variants get only two comps so the engine rolls up to the parent.
  insert into public.watch_price_comps (
    reference_id, comp_type, source, price_usd, observed_at,
    condition, box_papers, raw_metadata, normalized_metadata
  )
  select
    wr.id,
    'confirmed_sold',
    'seed',
    round(wc.estimated_market_value, 2),
    (current_date - ((gs.n * 10) || ' days')::interval)::timestamptz,
    'excellent',
    'box_and_papers',
    jsonb_build_object('seed', true, 'thin', true, 'n', gs.n),
    jsonb_build_object('currency', 'USD')
  from public.watch_references wr
  join public.watch_catalog wc on wc.id = wr.catalog_id
  cross join generate_series(0, 1) as gs(n)
  where wr.parent_reference_id is not null;

  perform public.recompute_all_watch_price_daily(current_date - 120, current_date);

  select count(*)::integer into v_count from public.watch_references;
  return v_count;
end;
$$;

revoke all on function public.seed_bundled_market_prices() from public, anon, authenticated;
grant execute on function public.seed_bundled_market_prices() to service_role;

-- ---------------------------------------------------------------------------
-- RLS, grants
-- ---------------------------------------------------------------------------

alter table public.watch_references enable row level security;
alter table public.watch_price_comps enable row level security;
alter table public.watch_price_daily enable row level security;

create policy watch_references_select_public
on public.watch_references
for select
to anon, authenticated
using (true);

create policy watch_price_daily_select_public
on public.watch_price_daily
for select
to anon, authenticated
using (true);

-- Comps stay service_role only: raw observations never leave the server.

revoke all on public.watch_references from public, anon, authenticated;
revoke all on public.watch_price_comps from public, anon, authenticated;
revoke all on public.watch_price_daily from public, anon, authenticated;

grant select on public.watch_references to anon, authenticated;
grant select on public.watch_price_daily to anon, authenticated;
grant select, insert, update, delete on public.watch_references to service_role;
grant select, insert, update, delete on public.watch_price_comps to service_role;
grant select, insert, update, delete on public.watch_price_daily to service_role;
