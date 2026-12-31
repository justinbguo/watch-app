begin;
select plan(42);

-- Helper: switch execution context to a specific authenticated user (simulating PostgREST JWT).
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

-- 1. Every table in public schema has RLS enabled.
select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and not c.relrowsecurity
  ),
  0,
  'Every public table has RLS enabled'
);

-- 2. anon role has only public market-pricing SELECT grants.
select is(
  (
    select count(*)::integer
    from information_schema.role_table_grants
    where grantee = 'anon'
      and table_schema = 'public'
      and not (
        privilege_type = 'SELECT'
        and table_name in ('watch_references', 'watch_price_daily')
      )
  ),
  0,
  'anon role has only market-pricing SELECT grants in public schema'
);

-- 3. authenticated role has zero privileges on private schema tables.
select is(
  (
    select count(*)::integer
    from information_schema.role_table_grants
    where grantee in ('anon', 'authenticated')
      and table_schema = 'private'
  ),
  0,
  'private schema tables are inaccessible to anon and authenticated'
);

-- 4. ai_calls and webhook_events have zero grants to authenticated.
select is(
  (
    select count(*)::integer
    from information_schema.role_table_grants
    where grantee = 'authenticated'
      and table_schema = 'public'
      and table_name in ('ai_calls', 'webhook_events')
  ),
  0,
  'ai_calls and webhook_events are service_role only'
);

-- Create test users A, B, C directly in auth.users (triggers handle_new_user).
insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('11111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated', 'alice@example.com', '{"display_name":"Alice","handle":"@alice"}'::jsonb, now(), now()),
  ('22222222-2222-2222-2222-222222222222', 'authenticated', 'authenticated', 'bob@example.com', '{"display_name":"Bob","handle":"@bob"}'::jsonb, now(), now()),
  ('33333333-3333-3333-3333-333333333333', 'authenticated', 'authenticated', 'carol@example.com', '{"display_name":"Carol","handle":"@carol"}'::jsonb, now(), now());

-- 5. Signup trigger initialized profile, entitlement, user_settings, and collection_summaries.
select is(
  (select handle from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  '@alice',
  'handle_new_user sets normalized handle on profile'
);
select is(
  (select show_collection_value from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  true,
  'profiles.show_collection_value defaults to true'
);
select is(
  (select count(*)::integer from public.user_settings where user_id = '11111111-1111-1111-1111-111111111111'),
  1,
  'handle_new_user creates owner-only user_settings row'
);
select is(
  (select count(*)::integer from private.collection_summaries where user_id = '11111111-1111-1111-1111-111111111111'),
  1,
  'handle_new_user creates private.collection_summaries row'
);

-- Seed Alice's private data as Alice.
select pg_temp.act_as('11111111-1111-1111-1111-111111111111');

insert into public.watches (id, user_id, brand, model, reference, cost, personal_notes, catalog_id)
values
  ('aaaaaaaa-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'Rolex', 'Submariner', '124060', 9500.00, 'Secret dealer note', 'rolex-submariner-124060'),
  ('aaaaaaaa-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'Omega', 'Speedmaster', '310.30.42.50.01.001', 6100.00, 'Paid cash', 'omega-speedmaster-professional'),
  ('aaaaaaaa-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'Tudor', 'Black Bay 58', 'M79030N-0001', 3400.00, 'Daily wearer', 'tudor-black-bay-58');

insert into public.watch_valuations (watch_id, estimated_value, source)
values
  ('aaaaaaaa-0000-0000-0000-000000000001', 10850.00, 'sample'),
  ('aaaaaaaa-0000-0000-0000-000000000002', 6400.00, 'sample'),
  ('aaaaaaaa-0000-0000-0000-000000000003', 3650.00, 'sample');

insert into public.wishlist_items (user_id, brand, model, reference, estimated_price, notes)
values ('11111111-1111-1111-1111-111111111111', 'Patek Philippe', 'Nautilus', '5711/1A-010', 110000.00, 'Target buy price');

select public.log_wear('aaaaaaaa-0000-0000-0000-000000000001', current_date, 'Private wrist note', null);

-- 9. Free-tier 10-watch cap allows watches 4-10 and blocks the 11th insert.
insert into public.watches (user_id, brand, model, reference)
values
  ('11111111-1111-1111-1111-111111111111', 'Seiko', 'SKX007', 'SKX007K2'),
  ('11111111-1111-1111-1111-111111111111', 'Casio', 'G-Shock GA-2100', 'GA-2100-1A1'),
  ('11111111-1111-1111-1111-111111111111', 'Cartier', 'Santos Medium', 'WSSA0029'),
  ('11111111-1111-1111-1111-111111111111', 'Grand Seiko', 'Snowflake', 'SBGA211'),
  ('11111111-1111-1111-1111-111111111111', 'Omega', 'Seamaster', '210.30.42.20.01.001'),
  ('11111111-1111-1111-1111-111111111111', 'Tudor', 'Pelagos', 'M25600TN-0001'),
  ('11111111-1111-1111-1111-111111111111', 'Rolex', 'Explorer', '124270');

select is(
  (select count(*)::integer from public.watches where user_id = '11111111-1111-1111-1111-111111111111'),
  10,
  'Free tier can own 10 watches'
);
select is(
  (public.get_my_entitlement_summary() ->> 'watch_limit')::integer,
  10,
  'me-entitlements summary reports Free watch_limit 10'
);
select is(
  (public.get_my_entitlement_summary() ->> 'can_add_watch')::boolean,
  false,
  'Free entitlement summary blocks adding past 10 watches'
);
select throws_ok(
  $$insert into public.watches (user_id, brand, model, reference)
    values ('11111111-1111-1111-1111-111111111111', 'IWC', 'Portugieser', 'IW371605')$$,
  'P0001',
  'watch_limit_reached',
  'Free tier blocks 11th owned watch at the database layer'
);

-- Restore Alice to the original 3 watches so later collection-value checks stay stable.
delete from public.watches
where user_id = '11111111-1111-1111-1111-111111111111'
  and id not in (
    'aaaaaaaa-0000-0000-0000-000000000001',
    'aaaaaaaa-0000-0000-0000-000000000002',
    'aaaaaaaa-0000-0000-0000-000000000003'
  );

-- 10. Alice cannot forge feed_unlocked_at on profiles.
select throws_ok(
  $$update public.profiles set feed_unlocked_at = now() where id = '11111111-1111-1111-1111-111111111111'$$,
  '42501',
  'feed_unlocked_at is managed by the server',
  'Authenticated user cannot forge feed_unlocked_at'
);

-- 11. Alice cannot modify her invite_code directly.
select throws_ok(
  $$update public.profiles set invite_code = 'forged123' where id = '11111111-1111-1111-1111-111111111111'$$,
  '42501',
  'invite_code cannot be modified',
  'Authenticated user cannot alter invite_code'
);

-- 12. Alice cannot directly update entitlements.
select throws_ok(
  $$update public.entitlements set tier = 'premium', plan = 'premium_annual' where user_id = '11111111-1111-1111-1111-111111111111'$$,
  '42501',
  null,
  'Authenticated user cannot write entitlements'
);

-- 13. Alice cannot directly insert into invites to forge referrals.
select throws_ok(
  $$insert into public.invites (inviter_id, invitee_id, invite_code, status)
    values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'fake', 'accepted')$$,
  '42501',
  null,
  'Authenticated user cannot directly insert invites'
);

-- 14. Locked Alice cannot bypass Feed gate via direct INSERT INTO feed_posts.
select throws_ok(
  $$insert into public.feed_posts (author_id, description)
    values ('11111111-1111-1111-1111-111111111111', 'Sneaky locked post')$$,
  '42501',
  null,
  'Locked user cannot insert general feed_posts directly'
);

-- 15. Alice cannot spoof notifications directly.
select throws_ok(
  $$insert into public.notifications (recipient_id, actor_id, kind)
    values ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'follow')$$,
  '42501',
  null,
  'Authenticated user cannot spoof notifications via direct insert'
);

-- Switch to Bob and verify ZERO cross-user leakage on private tables.
select pg_temp.act_as('22222222-2222-2222-2222-222222222222');

-- 16-22. Bob sees 0 rows in Alice's private tables.
select is((select count(*)::integer from public.watches where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'Bob cannot select Alice watches (cost/notes protected)');
select is((select count(*)::integer from public.watch_valuations), 0, 'Bob cannot select Alice individual watch_valuations');
select is((select count(*)::integer from public.wishlist_items where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'Bob cannot select Alice wishlist_items');
select is((select count(*)::integer from public.wear_logs where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'Bob cannot select Alice wear_logs');
select is((select count(*)::integer from public.user_settings where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'Bob cannot select Alice user_settings');
select is((select count(*)::integer from public.entitlements where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'Bob cannot select Alice entitlements');
select is((select count(*)::integer from public.events where user_id = '11111111-1111-1111-1111-111111111111'), 0, 'Bob cannot select Alice events');

-- 23. Bob CAN view Alice public collector profile via RPC, and gets ZERO private financial fields.
select is(
  (select (public.get_collector_profile('11111111-1111-1111-1111-111111111111') ->> 'collection_value_cents')::bigint),
  2090000::bigint,
  'get_collector_profile exposes aggregate total when show_collection_value is true'
);
select is(
  (select (public.get_collector_profile('11111111-1111-1111-1111-111111111111') -> 'watches' -> 0) ? 'cost'),
  false,
  'get_collector_profile never includes individual watch cost'
);
select is(
  (select (public.get_collector_profile('11111111-1111-1111-1111-111111111111') -> 'wishlist' -> 0) ? 'estimated_price'),
  false,
  'get_collector_profile never includes wishlist target price'
);

-- 26. When Alice hides collection value, Bob sees null collection_value_cents and null rank.
select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
update public.profiles set show_collection_value = false where id = '11111111-1111-1111-1111-111111111111';

select pg_temp.act_as('22222222-2222-2222-2222-222222222222');
select is(
  (select public.get_collector_profile('11111111-1111-1111-1111-111111111111') ->> 'collection_value_cents'),
  null,
  'Hidden collection value returns null to other collectors'
);
select is(
  (select count(*)::integer from public.get_leaderboard('US', 50) where user_id = '11111111-1111-1111-1111-111111111111'),
  0,
  'Hidden collection value excludes collector from leaderboard'
);

-- 28. Paid entitlement upgrade (service_role) lifts 10-watch cap.
select pg_temp.reset_role();
update public.entitlements
set tier = 'standard', plan = 'standard_annual', status = 'active', source = 'superwall'
where user_id = '11111111-1111-1111-1111-111111111111';

select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
select lives_ok(
  $$insert into public.watches (user_id, brand, model, reference)
    values ('11111111-1111-1111-1111-111111111111', 'Seiko', 'SKX007', 'SKX007K2')$$,
  'Active paid entitlement allows unlimited watches'
);

-- Lifetime stays paid with a null expiry, and a refund drops it.
select pg_temp.reset_role();
update public.entitlements
set tier = 'standard', plan = 'lifetime', status = 'active', expires_at = null, source = 'superwall'
where user_id = '11111111-1111-1111-1111-111111111111';
select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
select is(
  (public.get_my_entitlement_summary() ->> 'watch_limit'),
  null,
  'Lifetime entitlement summary has no watch limit'
);
select pg_temp.reset_role();
select ok(private.has_paid_entitlement('11111111-1111-1111-1111-111111111111'), 'Lifetime with no expiry stays paid');

update public.entitlements
set tier = 'free', plan = 'free', status = 'expired', source = 'superwall'
where user_id = '11111111-1111-1111-1111-111111111111';
select ok(not private.has_paid_entitlement('11111111-1111-1111-1111-111111111111'), 'Refunded Lifetime loses paid access');


-- 29. Blocking hides profile both ways and clears follows in both directions.
insert into public.follows (follower_id, followee_id)
values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222');

select pg_temp.act_as('22222222-2222-2222-2222-222222222222');
insert into public.follows (follower_id, followee_id)
values ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111');

insert into public.user_blocks (blocker_id, blocked_id)
values ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111');

select is(
  (select public.get_collector_profile('11111111-1111-1111-1111-111111111111')),
  null,
  'Blocked user profile returns null'
);

select pg_temp.reset_role();
select is(
  (select count(*)::integer from public.follows
   where (follower_id = '11111111-1111-1111-1111-111111111111' and followee_id = '22222222-2222-2222-2222-222222222222')
      or (follower_id = '22222222-2222-2222-2222-222222222222' and followee_id = '11111111-1111-1111-1111-111111111111')),
  0,
  'Blocking removes follows in both directions'
);

-- 31. Canceled subscription keeps paid access through expires_at.
update public.entitlements
set status = 'canceled', expires_at = now() + interval '7 days'
where user_id = '11111111-1111-1111-1111-111111111111';

select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
select lives_ok(
  $$insert into public.watches (user_id, brand, model, reference)
    values ('11111111-1111-1111-1111-111111111111', 'Grand Seiko', 'Snowflake', 'SBGA211')$$,
  'Canceled paid subscription retains unlimited watch access until expires_at'
);

-- 32. Client cannot insert a future-dated valuation to game the leaderboard.
select throws_ok(
  $$insert into public.watch_valuations (watch_id, valued_at, estimated_value, source)
    values (
      (select id from public.watches where user_id = '11111111-1111-1111-1111-111111111111' limit 1),
      now() + interval '30 days',
      9999999.00,
      'manual'
    )$$,
  '22007',
  'future_valuation_disallowed',
  'Future-dated client valuation is blocked'
);

-- 33. Client-supplied future created_at on feed_posts is clamped to now().
select pg_temp.reset_role();
select set_config('app.allow_protected_profile_update', 'on', true);
update public.profiles set feed_unlocked_at = now() where id = '11111111-1111-1111-1111-111111111111';
select pg_temp.act_as('11111111-1111-1111-1111-111111111111');

insert into public.feed_posts (author_id, description, created_at)
values ('11111111-1111-1111-1111-111111111111', 'Trying to pin top of feed', '2099-01-01T00:00:00Z');

select ok(
  (select created_at <= now() + interval '5 seconds'
   from public.feed_posts
   where author_id = '11111111-1111-1111-1111-111111111111'
     and description = 'Trying to pin top of feed'
   limit 1),
  'Client-supplied future feed_posts.created_at is clamped to now()'
);

-- Collection value reveal is once per user and cannot be forged.
select pg_temp.act_as('11111111-1111-1111-1111-111111111111');
select is(
  (select collection_value_revealed_at from public.user_settings where user_id = '11111111-1111-1111-1111-111111111111'),
  null,
  'Fresh collector has not revealed collection value'
);
select ok(public.reveal_collection_value() is not null, 'reveal_collection_value records the first reveal');
select throws_ok(
  $$update public.user_settings set collection_value_revealed_at = null where user_id = '11111111-1111-1111-1111-111111111111'$$,
  '42501',
  'collection_value_revealed_at is managed by the server',
  'Authenticated user cannot clear the collection value reveal'
);

select * from finish();
rollback;
