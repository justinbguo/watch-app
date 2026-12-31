-- Indexed candidate lookup for a scan, sibling price groups, and traits that tell versions apart.
-- A 41k-reference catalog must not page every row on every scan.

alter table public.watch_references
  add column if not exists price_group_id text,
  add column if not exists distinguishing_traits jsonb not null default '{}'::jsonb;

create index if not exists watch_references_price_group_idx
  on public.watch_references (price_group_id)
  where price_group_id is not null;

create index if not exists watch_models_brand_lower_idx
  on public.watch_models (lower(brand));

-- Small candidate set for one scan. Brand is required. Tokens and refs narrow the versions.
create function public.match_watch_candidates(
  p_brand text,
  p_tokens text[] default '{}',
  p_refs text[] default '{}'
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_brand text := lower(trim(coalesce(p_brand, '')));
  v_models jsonb;
  v_refs jsonb;
begin
  if v_brand = '' then
    return jsonb_build_object('models', '[]'::jsonb, 'references', '[]'::jsonb);
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', m.id, 'brand', m.brand, 'name', m.name, 'aliases', to_jsonb(m.aliases), 'rank', m.rank
  ) order by m.id), '[]'::jsonb)
  into v_models
  from public.watch_models m
  where lower(m.brand) = v_brand
     or lower(replace(m.brand, ' ', '')) = replace(v_brand, ' ', '');

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'model_id', c.model_id,
    'reference', c.reference_number,
    'dial_color', c.dial_color,
    'case_material', c.case_material,
    'size_mm', c.size_mm,
    'years', c.years,
    'price_group_id', c.price_group_id,
    'distinguishing_traits', c.distinguishing_traits
  ) order by c.id), '[]'::jsonb)
  into v_refs
  from (
    select r.*
    from public.watch_references r
    where r.model_id in (select m.id from public.watch_models m
                         where lower(m.brand) = v_brand
                            or lower(replace(m.brand, ' ', '')) = replace(v_brand, ' ', ''))
      and (
        (
          coalesce(array_length(p_refs, 1), 0) > 0
          and exists (
            select 1 from unnest(p_refs) q
            where lower(regexp_replace(r.reference_number, '[^a-zA-Z0-9]', '', 'g'))
                = lower(regexp_replace(q, '[^a-zA-Z0-9]', '', 'g'))
               or lower(regexp_replace(r.reference_number, '[^a-zA-Z0-9]', '', 'g'))
                like lower(regexp_replace(q, '[^a-zA-Z0-9]', '', 'g')) || '%'
          )
        )
        or (
          coalesce(array_length(p_tokens, 1), 0) > 0
          and exists (
            select 1
            from public.watch_models m
            where m.id = r.model_id
              and exists (
                select 1 from unnest(p_tokens) t
                where length(t) >= 3
                  and (
                    position(lower(t) in lower(m.name)) > 0
                    or exists (select 1 from unnest(m.aliases) a where position(lower(t) in lower(a)) > 0)
                  )
              )
          )
        )
        or (
          coalesce(array_length(p_refs, 1), 0) = 0
          and coalesce(array_length(p_tokens, 1), 0) = 0
        )
      )
    order by r.id
    limit 200
  ) c;

  return jsonb_build_object('models', v_models, 'references', coalesce(v_refs, '[]'::jsonb));
end;
$$;

revoke all on function public.match_watch_candidates(text, text[], text[]) from public, anon, authenticated;
grant execute on function public.match_watch_candidates(text, text[], text[]) to service_role;

-- Sibling versions of one model whose latest prices sit within 10% share a group.
-- Deterministic: models and references ordered by id, groups named model_id:n.
create function public.recompute_price_groups()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_model text;
  v_id text;
  v_price numeric;
  v_group integer;
  v_anchor numeric;
  v_count integer := 0;
begin
  update public.watch_references set price_group_id = null, distinguishing_traits = '{}'::jsonb;

  for v_model in
    select distinct model_id from public.watch_references where model_id is not null order by 1
  loop
    v_group := 0;
    v_anchor := null;
    for v_id, v_price in
      select r.id, p.value_usd
      from public.watch_references r
      left join lateral (
        select d.smoothed_usd as value_usd
        from public.watch_price_daily d
        where d.reference_id = r.id
        order by d.priced_on desc
        limit 1
      ) p on true
      where r.model_id = v_model
      order by coalesce(p.value_usd, 0), r.id
    loop
      if v_price is null then
        update public.watch_references
          set price_group_id = v_model || ':unpriced'
          where id = v_id;
      else
        if v_anchor is null or v_price / v_anchor > 1.10 then
          v_group := v_group + 1;
          v_anchor := v_price;
        end if;
        update public.watch_references
          set price_group_id = v_model || ':' || v_group
          where id = v_id;
      end if;
      v_count := v_count + 1;
    end loop;

    update public.watch_references r
    set distinguishing_traits = jsonb_strip_nulls(jsonb_build_object(
      'dial_color', case when (
        select count(distinct dial_color) from public.watch_references x
        where x.model_id = v_model and x.dial_color <> 'unknown'
      ) > 1 then r.dial_color else null end,
      'case_material', case when (
        select count(distinct case_material) from public.watch_references x
        where x.model_id = v_model and x.case_material <> 'unknown'
      ) > 1 then r.case_material else null end,
      'size_mm', case when (
        select count(distinct size_mm) from public.watch_references x
        where x.model_id = v_model and x.size_mm is not null
      ) > 1 then r.size_mm else null end
    ))
    where r.model_id = v_model;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.recompute_price_groups() from public, anon, authenticated;
grant execute on function public.recompute_price_groups() to service_role;
