begin;
select plan(31);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'authenticated', 'authenticated', 'admin@example.com', '{"display_name":"Admin"}'::jsonb, now(), now()),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2', 'authenticated', 'authenticated', 'member@example.com', '{"display_name":"Member"}'::jsonb, now(), now());

insert into public.admins (user_id, note)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'test admin');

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

select is(
  (select count(*)::integer from public.app_config),
  6,
  'app_config is seeded with the six current runtime values'
);
select is((select value from public.app_config where key = 'free_watch_cap'), '10'::jsonb, 'free watch cap is 10');
select is((select value from public.app_config where key = 'daily_scan_limit'), '{"free": 5, "paid": 50}'::jsonb, 'daily scan limits match production defaults');
select is((select value from public.app_config where key = 'ai_spend_cap'), '{"daily_usd": 10, "alert_usd": 5}'::jsonb, 'AI spend cap matches private.ai_budget');
select is((select value from public.app_config where key = 'photo_search_enabled'), 'false'::jsonb, 'photo search starts off');
select is((select value from public.app_config where key = 'feed_invite_count'), '3'::jsonb, 'Feed invite count is 3');
select is((select value from public.app_config where key = 'ebay_daily_stop'), '4900'::jsonb, 'eBay daily stop is 4900');

select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname in ('admins', 'app_config', 'app_config_audit')
      and c.relrowsecurity
  ),
  3,
  'admins, app_config, and app_config_audit have RLS enabled'
);

select is(
  (
    select count(*)::integer
    from information_schema.role_table_grants
    where grantee in ('anon', 'authenticated')
      and table_schema = 'public'
      and table_name in ('admins', 'app_config', 'app_config_audit')
  ),
  0,
  'anon and authenticated have no table grants on admin tables'
);

-- Non-admin signed-in collector
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2');
select is(public.admin_session() ->> 'is_admin', 'false', 'a collector is not an admin');
select throws_ok('select public.admin_ai_spend(7)', '42501', 'not_admin', 'non-admin gets no AI spend');
select throws_ok('select public.admin_metrics(7)', '42501', 'not_admin', 'non-admin gets no metrics');
select throws_ok('select public.admin_list_config()', '42501', 'not_admin', 'non-admin gets no config');
select throws_ok('select public.admin_config_audit(10)', '42501', 'not_admin', 'non-admin gets no audit log');
select throws_ok($$select public.admin_update_config('free_watch_cap', '4'::jsonb)$$, '42501', 'not_admin', 'non-admin cannot change config');
select throws_ok('select * from public.app_config', '42501', null, 'non-admin cannot read app_config directly');
select throws_ok('select * from public.admins', '42501', null, 'non-admin cannot read the allowlist');
select throws_ok('select * from public.app_config_audit', '42501', null, 'non-admin cannot read the audit log');
select is(
  public.get_public_app_config() ->> 'free_watch_cap',
  '10',
  'a signed-in collector can read public config keys'
);
select ok(
  public.get_public_app_config() -> 'ai_spend_cap' is null,
  'public config hides private keys'
);

-- Anonymous
select pg_temp.act_as_anon();
select throws_ok('select public.admin_session()', '42501', null, 'anon cannot probe admin session');
select throws_ok('select public.admin_ai_spend(7)', '42501', null, 'anon gets no AI spend');
select throws_ok('select public.admin_metrics(7)', '42501', null, 'anon gets no metrics');
select throws_ok('select public.get_public_app_config()', '42501', null, 'anon cannot read public config');

-- Admin
select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1');
select is(public.admin_session() ->> 'is_admin', 'true', 'allowlisted user is an admin');
select ok(jsonb_typeof(public.admin_ai_spend(7)) = 'object', 'admin can read AI spend');
select ok(jsonb_typeof(public.admin_metrics(7)) = 'object', 'admin can read metrics');
select is(jsonb_array_length(public.admin_list_config()), 6, 'admin can list config');
select is(
  public.admin_update_config('free_watch_cap', '4'::jsonb) ->> 'key',
  'free_watch_cap',
  'admin can update a config value'
);
select throws_ok(
  $$select public.admin_update_config('free_watch_cap', '"nope"'::jsonb)$$,
  '22023',
  'config_type_mismatch',
  'config updates keep the JSON type'
);
select pg_temp.reset_role();
select is(
  (select count(*)::integer from public.app_config_audit where key = 'free_watch_cap'),
  1,
  'config updates write an audit row'
);

select pg_temp.reset_role();
select * from finish();
rollback;
