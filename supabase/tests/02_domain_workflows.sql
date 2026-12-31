begin;
select plan(28);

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

-- Create 5 users so user 1 can receive 3 invites and unlock the Feed.
insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('10000000-0000-0000-0000-000000000001', 'authenticated', 'authenticated', 'u1@example.com', '{"display_name":"Maya","handle":"@maya"}'::jsonb, now(), now()),
  ('10000000-0000-0000-0000-000000000002', 'authenticated', 'authenticated', 'u2@example.com', '{"display_name":"Julian","handle":"@julian"}'::jsonb, now(), now()),
  ('10000000-0000-0000-0000-000000000003', 'authenticated', 'authenticated', 'u3@example.com', '{"display_name":"Elena","handle":"@elena"}'::jsonb, now(), now()),
  ('10000000-0000-0000-0000-000000000004', 'authenticated', 'authenticated', 'u4@example.com', '{"display_name":"Noah","handle":"@noah"}'::jsonb, now(), now()),
  ('10000000-0000-0000-0000-000000000005', 'authenticated', 'authenticated', 'u5@example.com', '{"display_name":"Maya","handle":"@maya"}'::jsonb, now(), now());

-- 1. Duplicate handle at signup resolves cleanly without collision.
select ok(
  (select handle <> '@maya' and handle like '@maya_%' from public.profiles where id = '10000000-0000-0000-0000-000000000005'),
  'Signup trigger disambiguates duplicate handles'
);

-- 2-3. Handle availability RPC.
select pg_temp.act_as('10000000-0000-0000-0000-000000000001');
select is(public.check_handle_available('@maya'), true, 'Own handle reports available to owner');
select is(public.check_handle_available('@julian'), false, 'Another collector handle reports unavailable');

-- 4. Own invite code redemption fails.
select throws_ok(
  $$select public.redeem_invite_code((select invite_code from public.profiles where id = '10000000-0000-0000-0000-000000000001'))$$,
  'P0001',
  'own_code',
  'Cannot redeem own invite code'
);

-- 5-7. Three friends redeem Maya's invite code; 3rd unlocks Maya's feed; duplicate fails.
select pg_temp.reset_role();
create temp table _maya_code as select invite_code from public.profiles where id = '10000000-0000-0000-0000-000000000001';
grant select on _maya_code to authenticated;

select pg_temp.act_as('10000000-0000-0000-0000-000000000002');
select is(
  (public.redeem_invite_code((select invite_code from _maya_code)) ->> 'accepted_count')::integer,
  1,
  '1st friend invite increments accepted_count to 1'
);

select throws_ok(
  $$select public.redeem_invite_code((select invite_code from _maya_code))$$,
  'P0001',
  'already_redeemed',
  'Duplicate redemption by same friend fails'
);

select pg_temp.act_as('10000000-0000-0000-0000-000000000003');
select ok((public.redeem_invite_code((select invite_code from _maya_code)) ->> 'accepted_count')::integer = 2, '2nd friend invite accepted');

select pg_temp.act_as('10000000-0000-0000-0000-000000000004');
select is(
  (public.redeem_invite_code((select invite_code from _maya_code)) ->> 'feed_unlocked')::boolean,
  true,
  '3rd friend invite unlocks inviter Feed'
);

-- 8-10. Wear log works even while Feed is locked (Julian is still locked) + idempotent post_wear_to_feed.
select pg_temp.act_as('10000000-0000-0000-0000-000000000002');
insert into public.watches (id, user_id, brand, model, reference, catalog_id)
values ('bbbbbbbb-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000002', 'Rolex', 'Submariner', '124060', 'rolex-submariner-124060');

insert into public.watch_valuations (watch_id, estimated_value, source)
values ('bbbbbbbb-0000-0000-0000-000000000001', 10850.00, 'sample');

create temp table _julian_wear as
select (public.log_wear('bbbbbbbb-0000-0000-0000-000000000001', current_date, 'Morning coffee', null)).id as id;
grant select on _julian_wear to authenticated;

select is(
  (select count(*)::integer from public.wear_logs where user_id = '10000000-0000-0000-0000-000000000002'),
  1,
  'log_wear creates one entry for today'
);

-- Re-logging same watch same day updates instead of duplicating.
select is(
  (public.log_wear('bbbbbbbb-0000-0000-0000-000000000001', current_date, 'Updated coffee note', 'u2/shot.jpg')).id,
  (select id from _julian_wear),
  'Second log_wear on same watch/day upserts in place'
);

create temp table _wear_post as
select (public.post_wear_to_feed((select id from _julian_wear))).id as id;
grant select on _wear_post to authenticated;

select is(
  (public.post_wear_to_feed((select id from _julian_wear))).id,
  (select id from _wear_post),
  'post_wear_to_feed works while locked and is idempotent'
);

-- 11. Editing wear-linked feed post syncs note back to wear_logs.
update public.feed_posts
set description = 'Edited from feed'
where id = (select id from _wear_post);

select is(
  (select note from public.wear_logs where id = (select id from _julian_wear)),
  'Edited from feed',
  'Updating wear-linked feed post syncs note back to wear_logs'
);

-- 12-15. Wishlist reorder and atomic move_wishlist_to_collection (with Free cap rollback safety).
select pg_temp.act_as('10000000-0000-0000-0000-000000000001');
insert into public.wishlist_items (id, user_id, brand, model, reference, estimated_price, rank, catalog_id)
values
  ('cccccccc-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Omega', 'Speedmaster Professional', '310.30.42.50.01.001', 5900.00, 0, 'omega-speedmaster-professional'),
  ('cccccccc-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'Tudor', 'Black Bay 58', 'M79030N-0001', 3300.00, 1, 'tudor-black-bay-58');

select public.reorder_wishlist(array[
  'cccccccc-0000-0000-0000-000000000002'::uuid,
  'cccccccc-0000-0000-0000-000000000001'::uuid
]);

select is(
  (select rank from public.wishlist_items where id = 'cccccccc-0000-0000-0000-000000000002'),
  0,
  'reorder_wishlist updates ranks atomically'
);

create temp table _moved_watch as
select (public.move_wishlist_to_collection('cccccccc-0000-0000-0000-000000000001', 5950.00, true, true, current_date, 'Mint set')).id as id;

select is(
  (select count(*)::integer from public.wishlist_items where id = 'cccccccc-0000-0000-0000-000000000001'),
  0,
  'move_wishlist_to_collection removes the wishlist item'
);
select is(
  (select count(*)::integer from public.watch_valuations where watch_id = (select id from _moved_watch)),
  13,
  'move_wishlist_to_collection copies 13 historical catalog valuations'
);

-- Fill Maya to 10 watches, then verify the 11th move fails and keeps the wishlist item.
insert into public.watches (user_id, brand, model, reference)
values
  ('10000000-0000-0000-0000-000000000001', 'Seiko', 'SKX007', 'SKX007K2'),
  ('10000000-0000-0000-0000-000000000001', 'Casio', 'G-Shock GA-2100', 'GA-2100-1A1'),
  ('10000000-0000-0000-0000-000000000001', 'Cartier', 'Santos Medium', 'WSSA0029'),
  ('10000000-0000-0000-0000-000000000001', 'Grand Seiko', 'Snowflake', 'SBGA211'),
  ('10000000-0000-0000-0000-000000000001', 'Omega', 'Seamaster', '210.30.42.20.01.001'),
  ('10000000-0000-0000-0000-000000000001', 'Tudor', 'Pelagos', 'M25600TN-0001'),
  ('10000000-0000-0000-0000-000000000001', 'Rolex', 'Explorer', '124270'),
  ('10000000-0000-0000-0000-000000000001', 'IWC', 'Portugieser', 'IW371605'),
  ('10000000-0000-0000-0000-000000000001', 'Breitling', 'Navitimer', 'AB0138241G1P1');

select throws_ok(
  $$select public.move_wishlist_to_collection('cccccccc-0000-0000-0000-000000000002', 3300.00)$$,
  'P0001',
  'watch_limit_reached',
  'move_wishlist_to_collection enforces Free 10-watch cap'
);
select is(
  (select count(*)::integer from public.wishlist_items where id = 'cccccccc-0000-0000-0000-000000000002'),
  1,
  'Failed move_wishlist_to_collection keeps wishlist item intact'
);

-- 16-20. Feed posts, likes, 1-level comments, @mention notifications, and locked 3-post preview.
-- Maya (unlocked) creates 4 posts so locked users can test the 3-post preview ceiling.
insert into public.feed_posts (id, author_id, description, rating_tenths, created_at)
values
  ('dddddddd-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Post 1', 84, now() - interval '4 minutes'),
  ('dddddddd-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'Post 2', 91, now() - interval '3 minutes'),
  ('dddddddd-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'Post 3', 75, now() - interval '2 minutes'),
  ('dddddddd-0000-0000-0000-000000000004', '10000000-0000-0000-0000-000000000001', 'Post 4', 96, now() - interval '1 minute');

select is(
  (select rating from public.feed_posts where id = 'dddddddd-0000-0000-0000-000000000001'),
  8::smallint,
  'Trigger syncs rating_tenths (84) to smallint rating (8)'
);

-- Elena (locked) calls get_feed and sees only 3 preview posts (not all 5).
select pg_temp.act_as('10000000-0000-0000-0000-000000000003');
select is(
  (select count(*)::integer from public.get_feed('for_you', 20)),
  3,
  'Locked user get_feed is capped at 3 preview posts'
);

-- Maya likes Julian's wear post and writes a root comment; Julian replies; Maya replies to Julian's reply mentioning @elena.
select pg_temp.act_as('10000000-0000-0000-0000-000000000001');
insert into public.feed_post_likes (post_id, user_id)
values ((select id from _wear_post), '10000000-0000-0000-0000-000000000001');

select is(
  (select like_count from public.feed_posts where id = (select id from _wear_post)),
  1,
  'feed_post_likes trigger increments like_count'
);

insert into public.feed_comments (id, post_id, author_id, body)
values ('eeeeeeee-0000-0000-0000-000000000001', (select id from _wear_post), '10000000-0000-0000-0000-000000000001', 'Clean Sub!');

select pg_temp.act_as('10000000-0000-0000-0000-000000000002');
insert into public.feed_comments (id, post_id, parent_id, author_id, body)
values ('eeeeeeee-0000-0000-0000-000000000002', (select id from _wear_post), 'eeeeeeee-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000002', 'Thanks @maya!');

select pg_temp.act_as('10000000-0000-0000-0000-000000000001');
insert into public.feed_comments (id, post_id, parent_id, author_id, body)
values ('eeeeeeee-0000-0000-0000-000000000003', (select id from _wear_post), 'eeeeeeee-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'Check this out @elena.');

select is(
  (select parent_id from public.feed_comments where id = 'eeeeeeee-0000-0000-0000-000000000003'),
  'eeeeeeee-0000-0000-0000-000000000001'::uuid,
  'Reply to a reply flattens to 1-level root parent_id'
);

-- Elena received a mention notification (and trailing period was trimmed).
select pg_temp.act_as('10000000-0000-0000-0000-000000000003');
select is(
  (select count(*)::integer from public.notifications where recipient_id = '10000000-0000-0000-0000-000000000003' and kind = 'mention'),
  1,
  'Comment @mention creates mention notification for Elena'
);

-- 21-24. 1:1 Collector Messaging: canonical single thread, unread counters, mark read, reactions.
select pg_temp.act_as('10000000-0000-0000-0000-000000000001');
create temp table _dm_thread as
select (public.open_or_create_thread('10000000-0000-0000-0000-000000000002', null)).id as id;
grant select on _dm_thread to authenticated;

select pg_temp.act_as('10000000-0000-0000-0000-000000000002');
select is(
  (public.open_or_create_thread('10000000-0000-0000-0000-000000000001', null)).id,
  (select id from _dm_thread),
  'open_or_create_thread reuses the same canonical thread from either side'
);

create temp table _dm_msg as
select (public.send_direct_message((select id from _dm_thread), 'Great piece!')).id as id;
grant select on _dm_msg to authenticated;

select pg_temp.act_as('10000000-0000-0000-0000-000000000001');
select is(
  (select unread_count from public.get_inbox_threads(10) where id = (select id from _dm_thread)),
  1,
  'send_direct_message increments recipient unread_count'
);

select public.mark_thread_read((select id from _dm_thread));
select is(
  (select unread_count from public.get_inbox_threads(10) where id = (select id from _dm_thread)),
  0,
  'mark_thread_read zeroes caller unread_count'
);

select is(
  (select public.toggle_message_reaction((select id from _dm_msg), '🔥') ->> '10000000-0000-0000-0000-000000000001'),
  '🔥',
  'toggle_message_reaction adds emoji reaction'
);

-- 25-26. Leaderboard ranking & catalog search.
select is(
  (select user_id from public.get_leaderboard('US', 10) where rank = 1),
  '10000000-0000-0000-0000-000000000002'::uuid,
  'Leaderboard ranks Julian #1 ($10,850 > Maya $6,400)'
);

select ok(
  (select count(*) >= 2 from public.search_watch_catalog('Submariner', 'Rolex', 10)),
  'search_watch_catalog finds Rolex Submariner references'
);

select * from finish();
rollback;
