begin;
select plan(5);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('ffffffff-ffff-ffff-ffff-fffffffffff1', 'authenticated', 'authenticated', 'log@example.com', '{"display_name":"Log"}'::jsonb, now(), now());

insert into public.scan_log (scan_id, request_id, user_id, function_name, step, status)
values (null, 'req-12345678', 'ffffffff-ffff-ffff-ffff-fffffffffff1', 'identify-watch', 'first_read', 'failed');

select ok(not has_table_privilege('authenticated', 'public.scan_log', 'SELECT'), 'the app cannot read the log');
select ok(not has_table_privilege('authenticated', 'public.scan_log', 'INSERT'), 'the app cannot write the log');
select ok(not has_table_privilege('anon', 'public.scan_log', 'SELECT'), 'a signed-out client cannot read the log');
select ok(not has_table_privilege('service_role', 'public.scan_log', 'UPDATE'), 'the server cannot rewrite the log');

delete from auth.users where id = 'ffffffff-ffff-ffff-ffff-fffffffffff1';
select is(
  (select count(*)::integer from public.scan_log where request_id = 'req-12345678'), 0, 'the log leaves with the account'
);

select * from finish();
rollback;
