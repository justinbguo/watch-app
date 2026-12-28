begin;
select plan(17);

create or replace function pg_temp.act_as(p_user_id uuid)
returns void
language plpgsql
as $$
begin
  execute 'set local role authenticated';
  perform set_config('request.jwt.claim.sub', p_user_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', p_user_id::text, 'role', 'authenticated')::text, true);
end;
$$;

create or replace function pg_temp.act_as_anon()
returns void
language plpgsql
as $$
begin
  execute 'set local role anon';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
end;
$$;

create or replace function pg_temp.reset_role()
returns void
language plpgsql
as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
end;
$$;

select ok(
  (select count(*) >= 42 from public.watch_references),
  'seed_bundled_market_prices populates the bundled catalog references'
);
select ok(
  (select count(*) > 0 from public.watch_price_daily),
  'seed writes a daily valuation cache'
);
select is(
  (select parent_reference_id from public.watch_references where id = 'omega-speedmaster-sapphire'),
  'omega-speedmaster-professional',
  'thin sapphire Speedmaster rolls up to the parent professional reference'
);

-- Isolated fixtures for math, independent of seed noise.
insert into public.watch_references (id, brand, model, reference_number, liquidity_tier)
values
  ('tb21-parent', 'Test', 'Parent', 'TB21-P', 'high'),
  ('tb21-child', 'Test', 'Child', 'TB21-C', 'low');
update public.watch_references set parent_reference_id = 'tb21-parent' where id = 'tb21-child';

insert into public.watch_price_comps (
  reference_id, comp_type, source, price_usd, observed_at, is_outlier, is_duplicate, is_ghost
)
values
  ('tb21-parent', 'confirmed_sold', 'seed', 100.00, '2026-12-20', false, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 102.00, '2026-12-19', false, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 101.00, '2026-12-18', false, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 99.00, '2026-12-17', false, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 100.00, '2026-12-16', false, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 98.00, '2026-12-15', false, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 400.00, '2026-12-14', true, false, false),
  ('tb21-parent', 'confirmed_sold', 'seed', 100.00, '2026-12-20', false, true, false),
  ('tb21-parent', 'asking_removed', 'seed', 250.00, '2026-10-01', false, false, true),
  ('tb21-child', 'confirmed_sold', 'seed', 80.00, '2026-12-20', false, false, false);

select public.recompute_watch_price_daily('tb21-parent', '2026-12-20', '2026-12-22');
select public.recompute_watch_price_daily('tb21-child', '2026-12-20', '2026-12-22');

select is(
  (select median_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-20'),
  100.00,
  'trimmed median ignores outlier, duplicate, and ghost comps'
);

select ok(
  (select smoothed_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-20')
    = (select median_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-20'),
  'first EMA-30 point equals the median'
);

select ok(
  abs(
    (select smoothed_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-21')
    - (
      0.06 * (select median_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-21')
      + 0.94 * (select smoothed_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-20')
    )
  ) < 0.02,
  'EMA-30 uses alpha 0.06'
);

select is(
  (select median_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-22'),
  (select median_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-21'),
  'missing daily comps carry the latest median forward'
);

select is(
  (select rolled_up_from from public.watch_price_daily where reference_id = 'tb21-child' and priced_on = '2026-12-20'),
  'tb21-child',
  'low-volume child reference rolls up to its parent'
);

select is(
  (select median_usd from public.watch_price_daily where reference_id = 'tb21-child' and priced_on = '2026-12-20'),
  (select median_usd from public.watch_price_daily where reference_id = 'tb21-parent' and priced_on = '2026-12-20'),
  'rolled-up child median matches the parent reference'
);

select is(
  (select count(*)::integer from information_schema.role_table_grants
    where table_schema = 'public' and table_name = 'watch_price_comps'
      and grantee in ('anon', 'authenticated')),
  0,
  'watch_price_comps stays service_role only'
);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('44444444-4444-4444-4444-444444444444', 'authenticated', 'authenticated', 'dana@example.com', '{"display_name":"Dana","handle":"@dana"}'::jsonb, now(), now());

select pg_temp.act_as('44444444-4444-4444-4444-444444444444');
select ok(
  (select count(*) > 0 from public.watch_references),
  'authenticated users can read watch_references'
);
select ok(
  (select count(*) > 0 from public.watch_price_daily),
  'authenticated users can read watch_price_daily'
);
select throws_ok(
  $$insert into public.watch_references (id, brand, model, reference_number) values ('forged', 'X', 'Y', 'Z')$$,
  '42501',
  null,
  'authenticated users cannot write watch_references'
);
select throws_ok(
  $$insert into public.watch_price_daily (reference_id, priced_on, median_usd, smoothed_usd, window_days)
    values ('tb21-parent', '2026-12-23', 1, 1, 30)$$,
  '42501',
  null,
  'authenticated users cannot write watch_price_daily'
);
select throws_ok(
  $$select count(*) from public.watch_price_comps$$,
  '42501',
  null,
  'authenticated users cannot read watch_price_comps'
);

select pg_temp.act_as_anon();
select ok(
  (select count(*) > 0 from public.watch_references),
  'anon can read watch_references'
);
select ok(
  (select count(*) > 0 from public.watch_price_daily),
  'anon can read watch_price_daily'
);

select pg_temp.reset_role();
select * from finish();
rollback;
