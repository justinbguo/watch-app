begin;
select plan(4);

select has_table('public', 'watch_scan_feedback', 'scan feedback table exists');
select has_function(
  'public',
  'record_scan_feedback',
  array['uuid', 'text', 'text', 'text', 'boolean', 'integer', 'integer', 'integer', 'integer'],
  'feedback RPC exists'
);
select has_view('public', 'watch_scan_accuracy_weekly', 'weekly accuracy view exists');

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('cccccccc-cccc-cccc-cccc-ccccccccccc1', 'authenticated', 'authenticated', 'feedback@example.com', '{"display_name":"Feedback"}'::jsonb, now(), now());

insert into public.watch_scans (id, user_id, traits, match, model_used)
values (
  'dddddddd-dddd-dddd-dddd-ddddddddddd1',
  'cccccccc-cccc-cccc-cccc-ccccccccccc1',
  '{}'::jsonb,
  '{"kind":"unknown"}'::jsonb,
  'test'
);

select throws_ok(
  $$select public.record_scan_feedback(
    'dddddddd-dddd-dddd-dddd-ddddddddddd1', 'Rolex', 'Submariner', null, false, 10, 20, 30, 40
  )$$,
  '42501',
  'not signed in',
  'unsigned callers cannot write feedback'
);

select * from finish();
rollback;
