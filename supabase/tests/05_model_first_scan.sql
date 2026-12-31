begin;
select plan(40);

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

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('55555555-5555-5555-5555-555555555551', 'authenticated', 'authenticated', 'erin@example.com', '{"display_name":"Erin"}'::jsonb, now(), now()),
  ('55555555-5555-5555-5555-555555555552', 'authenticated', 'authenticated', 'finn@example.com', '{"display_name":"Finn"}'::jsonb, now(), now());

-- ---------------------------------------------------------------------------
-- Models and reference facts
-- ---------------------------------------------------------------------------

select ok((select count(*) > 40 from public.watch_models), 'the migration seeds the canonical models');
select is(
  (select count(*)::integer from public.watch_references where catalog_id is not null and model_id is null),
  0,
  'every bundled reference is linked to a model'
);

-- ---------------------------------------------------------------------------
-- Estimates, on isolated rows
-- ---------------------------------------------------------------------------

insert into public.watch_models (id, brand, name, rank) values
  ('t-model', 'Testbrand', 'Diver', 2),
  ('t-unpriced', 'Testbrand', 'Ghost', 2);
insert into public.watch_references (id, brand, model, reference_number, model_id, dial_color, case_material)
values
  ('t-steel-black', 'Testbrand', 'Diver', 'T1', 't-model', 'black', 'steel'),
  ('t-steel-blue', 'Testbrand', 'Diver', 'T2', 't-model', 'blue', 'steel'),
  ('t-gold-black', 'Testbrand', 'Diver', 'T3', 't-model', 'black', 'yellow_gold'),
  ('t-unlinked', 'Testbrand', 'Diver', 'T4', null, 'black', 'steel');
insert into public.watch_price_daily (reference_id, priced_on, median_usd, smoothed_usd, p25_usd, p75_usd, window_days)
values
  ('t-steel-black', '2026-12-01', 900, 900, 800, 950, 30),
  ('t-steel-black', '2026-12-20', 1000, 1000, 900, 1100, 30),
  ('t-steel-blue', '2026-12-20', 1200, 1200, null, null, 30),
  ('t-gold-black', '2026-12-20', 9000, 9000, 8000, 9900, 30),
  ('t-unlinked', '2026-12-20', 1, 1, 1, 1, 30);

select is(
  public.estimate_watch_value('t-model', 'black', 'steel'),
  '{"value_cents": 100000, "low_cents": 90000, "high_cents": 110000, "currency_code": "USD", "basis": "model", "sample_count": 0, "confidence": 0}'::jsonb,
  'an estimate uses the latest price of the versions that fit metal and dial'
);
select is(
  (public.estimate_watch_value('t-model', 'green', 'steel') ->> 'value_cents')::integer,
  110000,
  'no version with that dial: the estimate stays inside the metal'
);
select is(
  (public.estimate_watch_value('t-model', 'black', 'platinum') ->> 'value_cents')::integer,
  120000,
  'no version in that metal: the estimate is the median of the whole model'
);
select is(
  public.estimate_watch_value('t-model', p_reference_id => 't-gold-black') ->> 'basis',
  'reference',
  'a picked reference is priced on its own'
);
select is(public.estimate_watch_value('t-unpriced'), null::jsonb, 'no price on file means no estimate');

-- ---------------------------------------------------------------------------
-- Scans: the owner reads their own and records a pick, nothing else
-- ---------------------------------------------------------------------------

insert into public.watch_scans (id, user_id, traits, match, model_used) values
  ('55555555-0000-0000-0000-000000000001', '55555555-5555-5555-5555-555555555551', '{}', '{"kind":"unknown"}', 'test'),
  ('55555555-0000-0000-0000-000000000002', '55555555-5555-5555-5555-555555555552', '{}', '{"kind":"unknown"}', 'test');

select pg_temp.act_as('55555555-5555-5555-5555-555555555551');
select results_eq(
  'select id from public.watch_scans',
  $$values ('55555555-0000-0000-0000-000000000001'::uuid)$$,
  'a user reads only their own scans'
);
select lives_ok(
  $$update public.watch_scans set chosen_model_id = 't-model', chosen_reference_id = 't-steel-black'
    where id = '55555555-0000-0000-0000-000000000001'$$,
  'the owner records a pick'
);
select is(
  (select chosen_reference_id from public.watch_scans where id = '55555555-0000-0000-0000-000000000001'),
  't-steel-black',
  'the pick is saved'
);
select throws_ok(
  $$update public.watch_scans set chosen_model_id = 't-unpriced'
    where id = '55555555-0000-0000-0000-000000000001'$$,
  '42501', null,
  'a picked reference must belong to the picked model'
);
update public.watch_scans set chosen_model_id = 't-model' where id = '55555555-0000-0000-0000-000000000002';
select throws_ok(
  $$update public.watch_scans set traits = '{"brand":"Forged"}' where id = '55555555-0000-0000-0000-000000000001'$$,
  '42501', null,
  'the owner cannot rewrite what the scan read'
);
select throws_ok(
  $$update public.watch_scans set photo_path = 'x', photo_sha256 = 'x' where id = '55555555-0000-0000-0000-000000000001'$$,
  '42501', null,
  'the owner cannot point a scan at another photo'
);
select throws_ok(
  $$insert into public.watch_scans (user_id, traits, match, model_used)
    values ('55555555-5555-5555-5555-555555555551', '{}', '{}', 'forged')$$,
  '42501', null,
  'clients cannot insert scans'
);
select throws_ok(
  $$delete from public.watch_scans$$,
  '42501', null,
  'clients cannot delete scans'
);

-- ---------------------------------------------------------------------------
-- Server-only tables and functions
-- ---------------------------------------------------------------------------

select throws_ok($$select * from public.watch_artworks$$, '42501', null, 'clients cannot read the artwork table');
select throws_ok(
  $$insert into public.watch_artworks (key, model_id, dial_color, case_material, bezel_type, strap_type, status)
    values ('forged', 't-model', 'black', 'steel', 'dive', 'rubber', 'pending')$$,
  '42501', null,
  'clients cannot write artwork'
);
select throws_ok($$select * from public.scan_review_queue$$, '42501', null, 'clients cannot read the review queue');
select throws_ok(
  $$insert into public.scan_review_queue (brand_key, name_key, brand, name) values ('a', 'b', 'A', 'B')$$,
  '42501', null,
  'clients cannot write the review queue'
);
select throws_ok($$select public.queue_unlisted_model('A', 'B')$$, '42501', null, 'clients cannot call the queue function');
select throws_ok(
  $$select public.claim_watch_artwork('55555555-5555-5555-5555-555555555551', 'k', '{}', 'm', 5, '4 minutes')$$,
  '42501', null,
  'clients cannot claim artwork'
);
select throws_ok(
  $$insert into public.watch_models (id, brand, name, rank) values ('forged', 'A', 'B', 1)$$,
  '42501', null,
  'clients cannot write models'
);
select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('watch-artwork', 'forged.png')$$,
  '42501', null,
  'clients cannot upload to the artwork bucket'
);
select ok((select count(*) > 0 from public.watch_models), 'signed-in users can read models');

select pg_temp.reset_role();
select is(
  (select chosen_model_id from public.watch_scans where id = '55555555-0000-0000-0000-000000000002'),
  null,
  'one user cannot change another user''s scan'
);

-- ---------------------------------------------------------------------------
-- Artwork claims
-- ---------------------------------------------------------------------------

create or replace function pg_temp.claim(p_user text, p_key text, p_limit integer default 5)
returns text
language sql
as $$
  select public.claim_watch_artwork(
    ('55555555-5555-5555-5555-55555555555' || p_user)::uuid, p_key,
    '{"model_id":"t-model","dial_color":"black","case_material":"steel","bezel_type":"dive","bezel_color":"black","strap_type":"rubber"}',
    'test-image-model', p_limit, '4 minutes'
  ) ->> 'status';
$$;

select is(pg_temp.claim('1', 'look-a'), 'claimed', 'the first claim on a look wins');
select is(pg_temp.claim('2', 'look-a'), 'pending', 'a second claim on the same look waits');
select is(
  (select count(*)::integer from public.ai_calls where kind = 'artwork' and user_id::text like '55555555-%'),
  1,
  'two claims on one look record one paid call'
);

update public.watch_artworks set started_at = now() - interval '5 minutes' where key = 'look-a';
select is(pg_temp.claim('2', 'look-a'), 'claimed', 'a stuck claim can be taken over');
update public.watch_artworks set status = 'failed' where key = 'look-a';
select is(pg_temp.claim('2', 'look-a'), 'claimed', 'a failed look can be tried a third time');
update public.watch_artworks set started_at = now() - interval '5 minutes' where key = 'look-a';
select is(pg_temp.claim('1', 'look-a'), 'failed', 'there is no fourth attempt');
update public.watch_artworks set status = 'ready', storage_path = 'look-a.png' where key = 'look-a';
select is(pg_temp.claim('1', 'look-a', 0), 'ready', 'a finished picture is free, even over the daily cap');
select is(pg_temp.claim('1', 'look-b', 1), 'capped', 'a user over the daily cap cannot start a new picture');
select is(
  (select count(*)::integer from public.watch_artworks where key = 'look-b'),
  0,
  'a capped claim leaves nothing behind'
);

-- ---------------------------------------------------------------------------
-- Quota, costs, review queue, account deletion
-- ---------------------------------------------------------------------------

select is(
  (public.reserve_ai_scan_slot('55555555-5555-5555-5555-555555555551', 'google', 'm') ->> 'remaining_24h')::integer,
  4,
  'artwork calls do not use up scans'
);
update public.ai_calls set status = 'error', cost_usd = 0.0005
where user_id = '55555555-5555-5555-5555-555555555551' and kind = 'scan';
select is(
  (public.reserve_ai_scan_slot('55555555-5555-5555-5555-555555555551', 'google', 'm') ->> 'remaining_24h')::integer,
  4,
  'a scan that the provider failed is given back'
);
select is(
  (select sum(cost_usd) from public.ai_calls where user_id = '55555555-5555-5555-5555-555555555551'),
  0.0005,
  'a cost below one cent is kept'
);

select public.queue_unlisted_model('Nomos', 'Tangente');
select public.queue_unlisted_model(' nomos ', 'TANGENTE');
select results_eq(
  $$select brand, name, seen_count from public.scan_review_queue where brand_key = 'nomos'$$,
  $$values ('Nomos', 'Tangente', 2)$$,
  'an unlisted model is counted once per name'
);

delete from auth.users where id = '55555555-5555-5555-5555-555555555551';
select is(
  (select count(*)::integer from public.watch_scans where user_id = '55555555-5555-5555-5555-555555555551'),
  0,
  'deleting an account deletes its scans'
);
select is(
  (select status from public.watch_artworks where key = 'look-a'),
  'ready',
  'the shared picture stays'
);

select * from finish();
rollback;
