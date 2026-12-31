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

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values
  ('30000000-0000-0000-0000-000000000001', 'authenticated', 'authenticated', 'msg1@example.com', '{"display_name":"Ada","handle":"@ada.msg"}'::jsonb, now(), now()),
  ('30000000-0000-0000-0000-000000000002', 'authenticated', 'authenticated', 'msg2@example.com', '{"display_name":"Bea","handle":"@bea.msg"}'::jsonb, now(), now()),
  ('30000000-0000-0000-0000-000000000003', 'authenticated', 'authenticated', 'msg3@example.com', '{"display_name":"Cyd","handle":"@cyd.msg"}'::jsonb, now(), now());

-- Unlock Ada so she can post; messaging itself does not need the Feed gate.
select pg_temp.reset_role();
select set_config('app.allow_protected_profile_update', 'on', true);
update public.profiles
set feed_unlocked_at = now()
where id in (
  '30000000-0000-0000-0000-000000000001',
  '30000000-0000-0000-0000-000000000002'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000001');
create temp table _msg_thread as
select (public.open_or_create_thread('30000000-0000-0000-0000-000000000002', '{"brand":"Rolex","model":"Submariner","reference":"124060","artwork_style":"submariner","market_value_cents":0}'::jsonb)).id as id;
grant select on _msg_thread to authenticated;

select ok(
  (select public.can_access_thread((select id from _msg_thread))),
  'Participant can access the thread'
);

create temp table _msg_line as
select (public.send_direct_message((select id from _msg_thread), 'Want to compare notes?')).id as id;
grant select on _msg_line to authenticated;

select is(
  (select count(*)::integer from public.direct_messages where thread_id = (select id from _msg_thread)),
  1,
  'Sender reads the message they just wrote'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
select is(
  (select unread_count from public.get_inbox_threads(10) where id = (select id from _msg_thread)),
  1,
  'Recipient inbox shows unread_count 1'
);
select is(
  (select body from public.get_thread_messages((select id from _msg_thread), 20) limit 1),
  'Want to compare notes?',
  'get_thread_messages returns the persisted line'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000003');
select is(
  (select count(*)::integer from public.message_threads where id = (select id from _msg_thread)),
  0,
  'A third collector cannot read the thread row'
);
select is(
  (select count(*)::integer from public.direct_messages where thread_id = (select id from _msg_thread)),
  0,
  'A third collector cannot read the messages'
);
select throws_ok(
  $$select public.send_direct_message((select id from _msg_thread), 'sneak in')$$,
  'P0002',
  'thread_not_found',
  'A third collector cannot send into the thread'
);
select throws_ok(
  $$select public.get_thread_messages((select id from _msg_thread), 20)$$,
  'P0002',
  'thread_not_found',
  'A third collector cannot list thread messages'
);

select pg_temp.act_as_anon();
select throws_ok(
  $$select public.get_inbox_threads(10)$$,
  '42501',
  null,
  'anon cannot read the inbox'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000001');
select throws_ok(
  $$insert into public.direct_messages (thread_id, sender_id, body)
    values ((select id from _msg_thread), '30000000-0000-0000-0000-000000000001', 'direct insert')$$,
  '42501',
  null,
  'Direct table inserts are revoked; sends go through the RPC'
);

-- Blocking hides the thread both ways and stops new messages.
insert into public.user_blocks (blocker_id, blocked_id)
values ('30000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000002');

select is(
  (select count(*)::integer from public.message_threads where id = (select id from _msg_thread)),
  0,
  'Blocker no longer sees the thread'
);
select is(
  (select count(*)::integer from public.get_inbox_threads(10) where id = (select id from _msg_thread)),
  0,
  'Blocked peer drops out of the inbox'
);
select throws_ok(
  $$select public.send_direct_message((select id from _msg_thread), 'after block')$$,
  'P0002',
  'thread_not_found',
  'Blocked collectors cannot send'
);
select throws_ok(
  $$select public.open_or_create_thread('30000000-0000-0000-0000-000000000002', null)$$,
  '42501',
  'user_blocked',
  'Blocked collectors cannot open a thread'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
select is(
  (select count(*)::integer from public.direct_messages where thread_id = (select id from _msg_thread)),
  0,
  'Blocked collector cannot read the other side of the thread'
);
select throws_ok(
  $$select public.toggle_message_reaction((select id from _msg_line), '🔥')$$,
  'P0002',
  'message_not_found',
  'Blocked collector cannot react'
);

-- Reactions stay participant-only after the block is lifted.
select pg_temp.reset_role();
delete from public.user_blocks
where blocker_id = '30000000-0000-0000-0000-000000000001'
  and blocked_id = '30000000-0000-0000-0000-000000000002';

select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
select is(
  (select public.toggle_message_reaction((select id from _msg_line), '⌚') ->> '30000000-0000-0000-0000-000000000002'),
  '⌚',
  'Unblocked participant can react again'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000003');
select throws_ok(
  $$update public.message_reactions set emoji = '😂' where message_id = (select id from _msg_line)$$,
  '42501',
  null,
  'A third collector cannot update someone else''s reaction row'
);

-- Reports: posts, comments, and messages.
select pg_temp.act_as('30000000-0000-0000-0000-000000000001');
insert into public.feed_posts (id, author_id, description)
values ('30000000-0000-0000-0000-00000000f001', '30000000-0000-0000-0000-000000000001', 'Ada wrist check');

select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
insert into public.feed_comments (id, post_id, author_id, body)
values ('30000000-0000-0000-0000-00000000c001', '30000000-0000-0000-0000-00000000f001', '30000000-0000-0000-0000-000000000002', 'Clean.');

select pg_temp.act_as('30000000-0000-0000-0000-000000000001');
select lives_ok(
  $$insert into public.content_reports (reporter_id, target_type, target_id, reason)
    values ('30000000-0000-0000-0000-000000000001', 'comment', '30000000-0000-0000-0000-00000000c001', 'Spam or scam')$$,
  'Collector can report a visible comment'
);
select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
select lives_ok(
  $$insert into public.content_reports (reporter_id, target_type, target_id, reason)
    values ('30000000-0000-0000-0000-000000000002', 'message', (select id from _msg_line), 'Harassment')$$,
  'Participant can report a direct message'
);
select pg_temp.act_as('30000000-0000-0000-0000-000000000001');
select throws_ok(
  $$insert into public.content_reports (reporter_id, target_type, target_id, reason)
    values ('30000000-0000-0000-0000-000000000001', 'post', '30000000-0000-0000-0000-00000000f001', 'Spam or scam')$$,
  '42501',
  null,
  'Authors cannot report their own post'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000003');
select throws_ok(
  $$insert into public.content_reports (reporter_id, target_type, target_id, reason)
    values ('30000000-0000-0000-0000-000000000003', 'message', (select id from _msg_line), 'Harassment')$$,
  '42501',
  null,
  'A third collector cannot report a message they cannot see'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
select lives_ok(
  $$insert into public.content_reports (reporter_id, target_type, target_id, reason)
    values ('30000000-0000-0000-0000-000000000002', 'post', '30000000-0000-0000-0000-00000000f001', 'Misleading watch details')$$,
  'Unlocked collector can report another collector''s post'
);

-- Realtime publication and replica identity
select pg_temp.reset_role();
select ok(
  exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'message_threads'
  ),
  'message_threads is published to supabase_realtime'
);
select ok(
  exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'direct_messages'
  ),
  'direct_messages is published to supabase_realtime'
);
select is(
  (select relreplident from pg_class where oid = 'public.message_threads'::regclass),
  'f',
  'message_threads uses replica identity full'
);
select is(
  (select relreplident from pg_class where oid = 'public.direct_messages'::regclass),
  'f',
  'direct_messages uses replica identity full'
);

select pg_temp.act_as('30000000-0000-0000-0000-000000000002');
select public.mark_thread_read((select id from _msg_thread));
select is(
  (select unread_count from public.get_inbox_threads(10) where id = (select id from _msg_thread)),
  0,
  'mark_thread_read clears the caller unread count'
);

select * from finish();
rollback;
