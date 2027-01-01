begin;
select plan(17);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('cccccccc-cccc-cccc-cccc-ccccccccccc1', 'authenticated', 'authenticated', 'owner@example.com', '{"display_name":"Owner"}'::jsonb, now(), now()),
  ('cccccccc-cccc-cccc-cccc-ccccccccccc2', 'authenticated', 'authenticated', 'other@example.com', '{"display_name":"Other"}'::jsonb, now(), now());

insert into public.watch_scans (id, user_id, traits, match, model_used, source_sha256, created_at)
values
  ('dddddddd-dddd-dddd-dddd-ddddddddddd1', 'cccccccc-cccc-cccc-cccc-ccccccccccc1', '{}', '{"kind":"unknown"}', 'test', 'abc', now()),
  ('dddddddd-dddd-dddd-dddd-ddddddddddd2', 'cccccccc-cccc-cccc-cccc-ccccccccccc1', '{}', '{"kind":"unknown"}', 'test', null, now()),
  ('dddddddd-dddd-dddd-dddd-ddddddddddd3', 'cccccccc-cccc-cccc-cccc-ccccccccccc1', '{}', '{"kind":"unknown"}', 'test', 'abc', now() - interval '25 hours');

create function pg_temp.reserve(p_user text, p_scan text) returns text language sql as $$
  select public.reserve_scan_follow_up(
    ('cccccccc-cccc-cccc-cccc-ccccccccccc' || p_user)::uuid, ('dddddddd-dddd-dddd-dddd-ddddddddddd' || p_scan)::uuid
  ) ->> 'status';
$$;

select is(pg_temp.reserve('2', '1'), 'not_found', 'another person cannot follow up on a scan');
select is(pg_temp.reserve('1', '2'), 'not_found', 'a scan with no photo hash cannot be followed up');
select is(pg_temp.reserve('1', '3'), 'not_found', 'a day-old scan cannot be followed up');
select is(pg_temp.reserve('1', '1'), 'ok', 'the owner can follow up');
select is((select count(*)::integer from public.ai_calls where kind = 'look' and model = 'follow-up'), 1, 'the read has a spend row');
select is(
  private.ai_calls_used_24h('cccccccc-cccc-cccc-cccc-ccccccccccc1', 'scan'), 0, 'a follow-up uses no scans'
);
select pg_temp.reserve('1', '1') from generate_series(1, 5);
select is(pg_temp.reserve('1', '1'), 'used_up', 'the seventh read of one scan is refused');

select ok(not has_table_privilege('service_role', 'public.watch_scan_evidence', 'UPDATE'), 'the server cannot change evidence');
select ok(not has_table_privilege('service_role', 'public.watch_scan_evidence', 'DELETE'), 'the server cannot delete evidence');
select ok(not has_table_privilege('authenticated', 'public.watch_scan_evidence', 'INSERT'), 'clients cannot write evidence directly');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"cccccccc-cccc-cccc-cccc-ccccccccccc1","role":"authenticated"}', true);

select throws_ok(
  $$select public.reserve_scan_follow_up('cccccccc-cccc-cccc-cccc-ccccccccccc1', 'dddddddd-dddd-dddd-dddd-ddddddddddd1')$$,
  '42501', null, 'clients cannot reserve a follow-up'
);
select is(
  public.record_scan_reference('dddddddd-dddd-dddd-dddd-ddddddddddd1', '126300', 'typed'), 'user_confirmed', 'a typed reference'
);
select is(
  public.record_scan_reference('dddddddd-dddd-dddd-dddd-ddddddddddd1', '126334', 'photo'), 'supported', 'a reference read in a photo'
);
select is(
  (select count(*)::integer from public.watch_scan_evidence where kind = 'reference'), 2, 'a later reference keeps the earlier one'
);
select throws_ok(
  $$select public.record_scan_reference('dddddddd-dddd-dddd-dddd-ddddddddddd1', '1', 'papers')$$,
  '22023', 'unknown source', 'the source must be known'
);

select set_config('request.jwt.claims', '{"sub":"cccccccc-cccc-cccc-cccc-ccccccccccc2","role":"authenticated"}', true);
select is((select count(*)::integer from public.watch_scan_evidence), 0, 'evidence is private');
select throws_ok(
  $$select public.record_scan_reference('dddddddd-dddd-dddd-dddd-ddddddddddd1', '126300', 'typed')$$,
  'P0002', 'scan not found', 'another person cannot add a reference'
);

select * from finish();
rollback;
