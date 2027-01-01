begin;
select plan(8);

insert into public.watch_models (id, brand, name, rank) values ('testbrand-a1', 'Testbrand', 'A1', 1), ('testbrand-b2', 'Testbrand', 'B2', 1);
insert into public.watch_catalog (id, brand, model, line_name, reference, estimated_market_value) values ('testbrand-a1-app', 'Testbrand', 'A1', 'A1', 'ZZ9', 100);
insert into public.watch_references (id, catalog_id, brand, model, reference_number, model_id)
values ('testbrand-a1-ref', 'testbrand-a1-app', 'Testbrand', 'A1', 'ZZ9', 'testbrand-a1'), ('testbrand-a1-other', null, 'Testbrand', 'A1', 'ZZ8', 'testbrand-a1');
insert into public.watch_artworks (key, model_id, dial_color, case_material, bezel_type, strap_type, status, storage_path, created_at)
values
  ('testbrand-a1.new', 'testbrand-a1', 'silver', 'steel', 'smooth', 'leather', 'ready', 'new.webp', now()),
  ('testbrand-a1.old', 'testbrand-a1', 'silver', 'unknown', 'smooth', 'leather', 'ready', 'old.webp', now() - interval '1 day'),
  ('testbrand-b2.x', 'testbrand-b2', 'silver', 'steel', 'smooth', 'leather', 'pending', null, now());
insert into public.watch_online_prices (key, brand, name, case_material, status, estimate, checked_at)
values
  ('testbrand.a1.steel.silver', 'Testbrand', 'A1', 'steel', 'ready', '{"value_cents":8000}', now()),
  ('testbrand.a1.unknown.silver', 'Testbrand', 'A1', 'unknown', 'ready', '{"value_cents":8000}', now()),
  ('testbrand.a1.resin.silver', 'Testbrand', 'A1', 'resin', 'ready', '{"value_cents":27500}', now()),
  ('testbrand.ref.zz9', 'Testbrand', 'A1', 'steel', 'ready', '{"value_cents":1}', now()),
  ('testbrand.b2.steel.silver', 'Testbrand', 'B2', 'steel', 'ready', '{"value_cents":9000}', now() - interval '31 days');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1","role":"authenticated"}', true);
select is((select count(*) from public.browse_watch_models()), (select count(*) from public.watch_models), 'every model is listed once');
select is((select picture_path from public.browse_watch_models() where id = 'testbrand-a1'), 'old.webp', 'the oldest picture stands for the model');
select is((select value_cents from public.browse_watch_models() where id = 'testbrand-a1'), 8000::bigint, 'the price is the middle one, without single versions');
select is((select picture_path from public.browse_watch_models() where id = 'testbrand-b2'), null, 'an unfinished picture is not shown');
select is((select value_cents from public.browse_watch_models() where id = 'testbrand-b2'), null, 'an old price is not shown');
select is((select catalog_ids from public.browse_watch_models() where id = 'testbrand-a1'), array['testbrand-a1-app'], 'a model names only the built-in watches it covers');
select is((select count(*)::integer from public.browse_watch_models() where name ilike '%power reserve%' and brand = 'Seiko'), 0, 'a name made of features is gone');
reset role;
set local role anon;
select throws_ok('select * from public.browse_watch_models()', '42501', null, 'a signed-out client cannot list models');

select * from finish();
rollback;
