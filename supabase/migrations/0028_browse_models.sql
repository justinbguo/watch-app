-- The app browses and searches every model, not only the watches built into it.

-- One row per model: the built-in watches it covers, its shared picture, and the middle of its known prices.
-- Definer, because clients may not read watch_artworks or watch_online_prices. Nothing here belongs to a person.
create or replace function public.browse_watch_models()
returns table (
  id text,
  brand text,
  name text,
  catalog_ids text[],
  picture_key text,
  picture_path text,
  value_cents bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    m.id, m.brand, m.name,
    coalesce((select array_agg(r.catalog_id order by r.catalog_id)
      from public.watch_references r where r.model_id = m.id and r.catalog_id is not null), '{}'),
    a.key, a.storage_path,
    coalesce((public.estimate_watch_value(m.id) ->> 'value_cents')::bigint, p.value_cents)
  from public.watch_models m
  -- The oldest picture, which is also the one a scan reuses.
  left join lateral (
    select w.key, w.storage_path
    from public.watch_artworks w
    where w.model_id = m.id and w.status = 'ready'
    order by w.created_at, w.key
    limit 1
  ) a on true
  -- One model has a price per metal and dial color. A single version's price would mislead, so those are left out.
  left join lateral (
    select percentile_disc(0.5) within group (order by (o.estimate ->> 'value_cents')::bigint) as value_cents
    from public.watch_online_prices o
    where o.brand = m.brand and o.name = m.name and o.status = 'ready'
      and o.key not like '%.ref.%' and o.key not like 'group.%'
      and o.checked_at > now() - interval '30 days'
  ) p on true
  order by m.id;
$$;

revoke all on function public.browse_watch_models() from public, anon;
grant execute on function public.browse_watch_models() to authenticated, service_role;

create index watch_online_prices_brand_name_idx on public.watch_online_prices (brand, name);

-- A scan added this from words on the dial, before the name check knew "power reserve" is a feature.
update public.scan_review_queue set status = 'rejected'
where brand = 'Seiko' and name = 'Seiko Automatic Power Reserve';
delete from public.watch_models where id = 'seiko-seiko-automatic-power-reserve';
