begin;
select plan(16);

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
  ('20000000-0000-0000-0000-000000000001', 'authenticated', 'authenticated', 'gate1@example.com', '{"display_name":"Ava","handle":"@ava"}'::jsonb, now(), now()),
  ('20000000-0000-0000-0000-000000000002', 'authenticated', 'authenticated', 'gate2@example.com', '{"display_name":"Ben","handle":"@ben"}'::jsonb, now(), now()),
  ('20000000-0000-0000-0000-000000000003', 'authenticated', 'authenticated', 'gate3@example.com', '{"display_name":"Cara","handle":"@cara"}'::jsonb, now(), now()),
  ('20000000-0000-0000-0000-000000000004', 'authenticated', 'authenticated', 'gate4@example.com', '{"display_name":"Drew","handle":"@drew"}'::jsonb, now(), now());

select pg_temp.act_as('20000000-0000-0000-0000-000000000001');
select is(
  (public.get_invite_gate() ->> 'accepted_count')::integer,
  0,
  'Fresh invite gate starts at 0 accepted friends'
);
select is(
  (public.get_invite_gate() ->> 'feed_unlocked')::boolean,
  false,
  'Fresh invite gate stays locked'
);
select ok(
  char_length(public.get_invite_gate() ->> 'invite_code') >= 8,
  'Invite gate returns the server-generated invite code'
);

create temp table _ava_code as
select public.get_invite_gate() ->> 'invite_code' as invite_code;
grant select on _ava_code to authenticated;

select pg_temp.act_as('20000000-0000-0000-0000-000000000002');
select ok((public.redeem_invite_code((select invite_code from _ava_code)) ->> 'accepted_count')::integer = 1, 'First friend redeem increments Ava');

select pg_temp.act_as('20000000-0000-0000-0000-000000000003');
select ok((public.redeem_invite_code((select invite_code from _ava_code)) ->> 'accepted_count')::integer = 2, 'Second friend redeem increments Ava');

select pg_temp.act_as('20000000-0000-0000-0000-000000000004');
select is(
  (public.redeem_invite_code((select invite_code from _ava_code)) ->> 'feed_unlocked')::boolean,
  true,
  'Third friend redeem unlocks the inviter'
);

select pg_temp.act_as('20000000-0000-0000-0000-000000000001');
select is(
  (public.get_invite_gate() ->> 'accepted_count')::integer,
  3,
  'Invite gate reports 3 accepted friends after unlock'
);
select is(
  (public.get_invite_gate() ->> 'feed_unlocked')::boolean,
  true,
  'Invite gate reports the server unlock'
);
select is(
  jsonb_array_length(public.get_invite_gate() -> 'invitees'),
  3,
  'Invite gate lists the three friends who joined'
);

-- Locked Ben can still read comments on a preview post from unlocked Ava.
insert into public.feed_posts (id, author_id, description)
values ('aaaaaaaa-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'Preview take');
insert into public.feed_comments (id, post_id, author_id, body)
values ('cccccccc-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'On the preview');

select pg_temp.act_as('20000000-0000-0000-0000-000000000002');
select is(
  (select count(*)::integer from public.get_feed_comments(array['aaaaaaaa-0000-0000-0000-000000000001']::uuid[])),
  1,
  'Locked collector can read comments on a preview post'
);

-- Paid Monthly unlocks Ben without three invites, and a lapse locks him again.
select pg_temp.reset_role();
update public.entitlements
set tier = 'standard', plan = 'standard_monthly', status = 'active',
    expires_at = now() + interval '30 days', source = 'superwall'
where user_id = '20000000-0000-0000-0000-000000000002';

select pg_temp.act_as('20000000-0000-0000-0000-000000000002');
select is(
  (public.get_invite_gate() ->> 'feed_unlocked')::boolean,
  true,
  'Paid Monthly unlocks the Feed without three invites'
);
select lives_ok(
  $$insert into public.feed_posts (author_id, description)
    values ('20000000-0000-0000-0000-000000000002', 'Paid take')$$,
  'Paid collector can publish while the invite gate is otherwise locked'
);
select is(
  (public.get_collector_profile('20000000-0000-0000-0000-000000000002') ->> 'is_paid')::boolean,
  true,
  'Collector profile reports paid access for the Pro badge'
);

select pg_temp.reset_role();
update public.entitlements
set tier = 'standard', plan = 'lifetime', status = 'active',
    expires_at = null, source = 'superwall'
where user_id = '20000000-0000-0000-0000-000000000002';
select pg_temp.act_as('20000000-0000-0000-0000-000000000002');
select is(
  public.feed_is_unlocked('20000000-0000-0000-0000-000000000002'),
  true,
  'Lifetime unlocks the Feed without three invites'
);

select pg_temp.reset_role();
update public.entitlements
set tier = 'free', plan = 'free', status = 'expired',
    expires_at = now() - interval '1 day', source = 'superwall'
where user_id = '20000000-0000-0000-0000-000000000002';
select pg_temp.act_as('20000000-0000-0000-0000-000000000002');
select is(
  (public.get_invite_gate() ->> 'feed_unlocked')::boolean,
  false,
  'A lapsed plan locks the Feed again without three invites'
);
select is(
  (public.get_collector_profile('20000000-0000-0000-0000-000000000002') ->> 'is_paid')::boolean,
  false,
  'Collector profile drops paid access after a lapse'
);

select pg_temp.reset_role();
select * from finish();
rollback;
