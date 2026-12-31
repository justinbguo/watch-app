begin;
select plan(8);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('99999999-9999-9999-9999-999999999991', 'authenticated', 'authenticated', 'lou@example.com', '{"display_name":"Lou"}'::jsonb, now(), now());
-- Rolled back at the end. Other rows would count toward the caps.
delete from public.ai_calls;

create function pg_temp.look() returns uuid language sql as $$
  select public.reserve_web_lookup('99999999-9999-9999-9999-999999999991');
$$;

select is((select value from private.ai_limit_settings where name = 'web_lookup_month'), 1000, 'the cap is what Google gives for free');
update private.ai_limit_settings set value = 2 where name = 'web_lookup_month';
insert into public.ai_calls (provider, model, status, kind, created_at)
values ('google', 'web-detection', 'ok', 'lookup', date_trunc('month', now(), 'UTC') - interval '1 second');

select isnt(pg_temp.look(), null, 'last month does not count');
select isnt(pg_temp.look(), null, 'the last search of the month is allowed');
select is(pg_temp.look(), null, 'then searches stop');
select is(private.ai_calls_used_24h('99999999-9999-9999-9999-999999999991', 'scan'), 0, 'a search never uses up a scan');

update private.ai_limit_settings set value = 1000 where name = 'web_lookup_month';
update private.ai_budget set daily_usd = 0;
select is(pg_temp.look(), null, 'searches stop with the daily budget');

set local role authenticated;
select throws_ok($$select public.reserve_web_lookup('99999999-9999-9999-9999-999999999991')$$, '42501', null, 'clients cannot reserve a search');
select throws_ok('select * from private.ai_limit_settings', '42501', null, 'clients cannot read the limits');
reset role;

select * from finish();
rollback;
