begin;
select plan(27);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('66666666-6666-6666-6666-666666666661', 'authenticated', 'authenticated', 'gail@example.com', '{"display_name":"Gail"}'::jsonb, now(), now()),
  ('66666666-6666-6666-6666-666666666662', 'authenticated', 'authenticated', 'hugo@example.com', '{"display_name":"Hugo"}'::jsonb, now(), now());

create function pg_temp.price(p_user text, p_key text, p_limit integer default 10)
returns text language sql as $$
  select public.claim_watch_price(
    ('66666666-6666-6666-6666-66666666666' || p_user)::uuid, p_key,
    '{"brand":"Timex","name":"T80","case_material":"steel"}', 'm', p_limit
  ) ->> 'status';
$$;

-- Prices
select is(pg_temp.price('1', 'a'), 'claimed', 'the first person searches');
select is(pg_temp.price('2', 'a'), 'pending', 'the second person waits for the same search');
update public.watch_online_prices set status = 'ready', estimate = '{"value_cents":100}', checked_at = now() where key = 'a';
select is(pg_temp.price('2', 'a', 0), 'ready', 'a found price is free, even over the daily cap');
update public.watch_online_prices set checked_at = now() - interval '31 days' where key = 'a';
select is(pg_temp.price('2', 'a', 0), 'capped', 'an old price needs a new search');
select is(pg_temp.price('2', 'a'), 'claimed', 'an old price is searched again');
select is((select estimate ->> 'value_cents' from public.watch_online_prices where key = 'a'), '100', 'a refresh keeps the old price until it is done');

select is(pg_temp.price('1', 'b'), 'claimed', 'another watch is another search');
update public.watch_online_prices set status = 'none', checked_at = now() where key = 'b';
select is(pg_temp.price('1', 'b'), 'none', 'no price is not searched again at once');
update public.watch_online_prices set checked_at = now() - interval '31 days' where key = 'b';
select is(pg_temp.price('1', 'b'), 'claimed', 'no price is searched again after 30 days');
update public.watch_online_prices set status = 'failed' where key = 'b';
select is(pg_temp.price('1', 'b'), 'none', 'a broken search waits an hour');
update public.watch_online_prices set started_at = now() - interval '2 hours' where key = 'b';
select is(pg_temp.price('1', 'b'), 'claimed', 'then it is tried again');
select is(pg_temp.price('1', 'c', 1), 'capped', 'the daily cap stops new searches');
select is((select count(*)::integer from public.watch_online_prices where key = 'c'), 0, 'a capped search leaves no row');

-- Private pictures
insert into public.watch_scans (id, user_id, traits, match, model_used)
values ('66666666-0000-0000-0000-000000000001', '66666666-6666-6666-6666-666666666661', '{}', '{"kind":"unlisted"}', 'm');
select is(
  public.claim_watch_artwork(
    '66666666-6666-6666-6666-666666666661', 'scan.1',
    '{"model_id":null,"scan_id":"66666666-0000-0000-0000-000000000001","dial_color":"black","case_material":"steel","bezel_type":"smooth","strap_type":"resin"}',
    'm', 5
  ) ->> 'status', 'claimed', 'an unlisted scan can claim its own picture');
select throws_ok(
  $$insert into public.watch_artworks (key, dial_color, case_material, bezel_type, strap_type, status) values ('x', 'a', 'a', 'a', 'a', 'failed')$$,
  '23514', null, 'a picture always belongs to a model or a scan');
delete from public.watch_scans where id = '66666666-0000-0000-0000-000000000001';
select is((select count(*)::integer from public.watch_artworks where key = 'scan.1'), 0, 'deleting the scan deletes its picture row');

-- Review queue
select public.queue_unlisted_model('Testbrand', 'Z-80') from generate_series(1, 3);
select public.queue_unlisted_model('TESTBRAND', 'z 80');
select public.queue_unlisted_model('Testbrand', 'Not A Watch');
select is((select seen_count from public.scan_review_open where name = 'Z-80'), 4, 'spellings of one name count together');
select is(
  public.review_scanned_model('Testbrand', 'Z80', true, 'Z80', array['Z-80']), 'testbrand-z80', 'approving adds the model');
select is((select aliases from public.watch_models where id = 'testbrand-z80'), array['Z-80'], 'with its other names');
select is((select count(*)::integer from public.scan_review_open where name in ('Z-80', 'z 80')), 0, 'and every spelling leaves the queue');
select is(public.review_scanned_model('testbrand', 'not a watch', false), null, 'rejecting adds nothing');
select is((select count(*)::integer from public.watch_models where name ilike 'not a watch'), 0, 'no model for a rejected name');
select throws_ok($$select public.review_scanned_model('Testbrand', 'Z80', true)$$, 'P0002', null, 'a name is reviewed once');

-- Access
set local role authenticated;
select throws_ok($$select * from public.watch_online_prices$$, '42501', null, 'clients cannot read the price table');
select throws_ok($$select * from public.scan_review_open$$, '42501', null, 'clients cannot read the review queue');
select throws_ok($$select public.review_scanned_model('a', 'b', true)$$, '42501', null, 'clients cannot approve models');
select throws_ok(
  $$select public.claim_watch_price('66666666-6666-6666-6666-666666666661', 'k', '{}', 'm', 5)$$,
  '42501', null, 'clients cannot claim a search');
reset role;

select * from finish();
rollback;
