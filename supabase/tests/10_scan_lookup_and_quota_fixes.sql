begin;
select plan(14);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'authenticated', 'authenticated', 'max@example.com', '{"display_name":"Max"}'::jsonb, now(), now());
-- Rolled back at the end. Other rows would count toward the caps.
delete from public.ai_calls;

-- 1. reserve_web_lookup partial index & failed/stale-pending exclusion
select has_index('public', 'ai_calls', 'ai_calls_lookup_active_idx', 'partial index exists for active monthly lookups');

update private.ai_limit_settings set value = 1 where name = 'web_lookup_month';
insert into public.ai_calls (user_id, provider, model, status, kind, created_at) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'google', 'web-detection', 'error', 'lookup', now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'google', 'web-detection', 'timeout', 'lookup', now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'google', 'web-detection', 'pending', 'lookup', now() - interval '6 minutes');
select isnt(
  public.reserve_web_lookup('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),
  null,
  'failed and stale pending lookups do not consume the monthly cap'
);
select is(
  public.reserve_web_lookup('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1'),
  null,
  'a recent pending lookup does count toward the monthly cap'
);

-- 2. get_my_entitlement_summary reads private.ai_limit_settings, and both functions coalesce missing settings
create function pg_temp.as_user(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', p_uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid::text, 'role', 'authenticated')::text, true);
end;
$$;

update private.ai_limit_settings set value = 12 where name = 'scan_free';
select pg_temp.as_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1');
set local role authenticated;
select is(
  (public.get_my_entitlement_summary() ->> 'ai_scans_limit_24h')::integer,
  12,
  'entitlement summary reflects raised scan_free setting'
);
reset role;

delete from private.ai_limit_settings where name in ('scan_free', 'scan_paid', 'web_lookup_month');
select is(
  (public.reserve_ai_scan_slot('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'openai', 'm') ->> 'limit_24h')::integer,
  5,
  'reserve_ai_scan_slot falls back to 5 when scan_free is missing'
);
select pg_temp.as_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1');
set local role authenticated;
select is(
  (public.get_my_entitlement_summary() ->> 'ai_scans_limit_24h')::integer,
  5,
  'entitlement summary falls back to 5 when scan_free is missing'
);
reset role;

insert into public.entitlements (user_id, tier, plan, status, source)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'standard', 'standard_annual', 'active', 'superwall')
on conflict (user_id) do update set tier = 'standard', plan = 'standard_annual', status = 'active';
select is(
  (public.reserve_ai_scan_slot('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'openai', 'm') ->> 'limit_24h')::integer,
  50,
  'reserve_ai_scan_slot falls back to 50 when scan_paid is missing'
);
select pg_temp.as_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1');
set local role authenticated;
select is(
  (public.get_my_entitlement_summary() ->> 'ai_scans_limit_24h')::integer,
  50,
  'entitlement summary falls back to 50 when scan_paid is missing'
);
reset role;

-- 3. events_insert_own rejects null user_id from authenticated clients, accepts own user_id
select pg_temp.as_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1');
set local role authenticated;
select throws_ok(
  $$insert into public.events (user_id, name, properties) values (null, 'ai_spend_paused', '{}'::jsonb)$$,
  '42501',
  null,
  'authenticated clients cannot insert system events with null user_id'
);
select lives_ok(
  $$insert into public.events (user_id, name, properties) values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'app_opened', '{}'::jsonb)$$,
  'authenticated clients can still insert their own events'
);
reset role;

-- 4. 24h price quota ignores free eBay-only lookups (cost_usd = 0) and counts pending and paid lookups
delete from public.ai_calls where kind = 'price';
insert into public.ai_calls (user_id, provider, model, status, kind, cost_usd, created_at) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'ebay', 'ebay', 'ok', 'price', 0, now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'ebay', 'ebay', 'ok', 'price', 0, now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'openai', 'm', 'pending', 'price', null, now() - interval '6 minutes');
select is(
  private.ai_calls_used_24h('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'price'),
  0,
  'free eBay-only price calls and stale pending calls do not burn the 24h price quota'
);
insert into public.ai_calls (user_id, provider, model, status, kind, cost_usd, created_at) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'openai', 'm', 'ok', 'price', 0.05, now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'openai', 'm', 'pending', 'price', null, now());
select is(
  private.ai_calls_used_24h('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'price'),
  2,
  'paid price calls and fresh pending price calls count toward the 24h price quota'
);

-- Free eBay-only lookups leave claim_watch_price uncapped at limit = 2 when only 1 paid call happened.
delete from public.ai_calls where kind = 'price';
insert into public.ai_calls (user_id, provider, model, status, kind, cost_usd, created_at) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'ebay', 'ebay', 'ok', 'price', 0, now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'ebay', 'ebay', 'ok', 'price', 0, now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'openai', 'm', 'ok', 'price', 0.05, now());
select is(
  public.claim_watch_price(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
    'free-ebay-test',
    '{"brand":"Timex","name":"T80","case_material":"steel"}',
    'm',
    2
  ) ->> 'status',
  'claimed',
  'claim_watch_price allows a new search after free eBay-only lookups'
);

delete from public.ai_calls where kind = 'price';
insert into public.ai_calls (user_id, provider, model, status, kind, cost_usd, created_at)
select 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'ebay', 'ebay', 'ok', 'price', 0, now()
from generate_series(1, 10);
select is(
  private.ai_calls_used_24h('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'price'),
  2,
  'a free eBay-only lookup counts as a fifth of a paid one'
);

select * from finish();
rollback;
