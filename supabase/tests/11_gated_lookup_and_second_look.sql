begin;
select plan(8);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', 'authenticated', 'authenticated', 'look@example.com', '{"display_name":"Look"}'::jsonb, now(), now());
delete from public.ai_calls;

create function pg_temp.second_look() returns uuid language sql as $$
  select public.reserve_ai_second_look('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
$$;

select isnt(pg_temp.second_look(), null, 'a second look is reserved while budget remains');
select is(private.ai_calls_used_24h('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', 'scan'), 0, 'a second look never uses up a scan');
select is(
  (select kind from public.ai_calls where user_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1' and kind = 'look' limit 1),
  'look',
  'the reservation is a look row'
);

update private.ai_budget set daily_usd = 0;
select is(pg_temp.second_look(), null, 'second looks stop with the daily budget');
update private.ai_budget set daily_usd = 10;

insert into public.watch_models (id, brand, name, rank) values ('t-gap', 'Testbrand', 'Gap', 2)
on conflict (id) do nothing;
insert into public.watch_references (id, brand, model, reference_number, model_id, dial_color, case_material)
values
  ('t-gap-a', 'Testbrand', 'Gap', 'G1', 't-gap', 'black', 'steel'),
  ('t-gap-b', 'Testbrand', 'Gap', 'G2', 't-gap', 'blue', 'steel')
on conflict (id) do nothing;
insert into public.watch_price_daily (reference_id, priced_on, median_usd, smoothed_usd, window_days)
values
  ('t-gap-a', '2026-12-01', 900, 900, 30),
  ('t-gap-a', '2026-12-20', 1000, 1000, 30),
  ('t-gap-b', '2026-12-20', 1200, 1200, 30)
on conflict (reference_id, priced_on) do update set smoothed_usd = excluded.smoothed_usd;

select results_eq(
  $$select value_usd from public.latest_model_reference_values('t-gap') order by value_usd$$,
  $$values (1000::numeric), (1200::numeric)$$,
  'latest prices ignore older days'
);

set local role authenticated;
select throws_ok($$select public.reserve_ai_second_look('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1')$$, '42501', null, 'clients cannot reserve a second look');
select throws_ok($$select * from public.latest_model_reference_values('t-gap')$$, '42501', null, 'clients cannot read sibling prices through the scan RPC');
reset role;

select has_function('public', 'reserve_ai_second_look', array['uuid'], 'reserve_ai_second_look exists');

select * from finish();
rollback;
