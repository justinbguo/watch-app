begin;
select plan(24);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('99999999-9999-9999-9999-999999999991', 'authenticated', 'authenticated', 'kim@example.com', '{"display_name":"Kim"}'::jsonb, now(), now());
-- Rolled back at the end.
delete from private.ebay_calls;
delete from public.events where name like 'ebay_calls_%';

create function pg_temp.told(p_name text) returns integer language sql as $$
  select count(*)::integer from public.events where name = p_name;
$$;
create function pg_temp.price(p_limit integer default 10) returns jsonb language sql as $$
  select public.claim_watch_price('99999999-9999-9999-9999-999999999991', 'k',
    '{"brand":"Timex","name":"T80","case_material":"steel"}', 'm', p_limit);
$$;

-- Budget
select results_eq('select daily_calls, refresh_calls from private.ebay_budget', 'values (4900, 4000)', 'the last 900 calls wait for new watches');
update private.ebay_budget set daily_calls = 3, refresh_calls = 2;
insert into private.ebay_calls values ((now() at time zone 'America/Los_Angeles')::date - 1, 5000);
select ok(public.take_ebay_call(true), 'yesterday does not count');
select is(pg_temp.told('ebay_calls_low'), 0, 'no event while calls are left');
select ok(public.take_ebay_call(false), 'a new watch takes a call too');
select is(pg_temp.told('ebay_calls_low'), 1, 'running low is recorded');
select ok(not public.take_ebay_call(true), 'then an old price is not refreshed');
select ok(public.take_ebay_call(false), 'but a new watch is still searched');
select ok(not public.take_ebay_call(false), 'until the day is used up');
select is((select calls from private.ebay_calls order by day desc limit 1), 3, 'a refused call is not counted');
select results_eq($$select pg_temp.told('ebay_calls_low'), pg_temp.told('ebay_calls_spent')$$, 'values (1, 1)', 'each event is sent once a day');

-- Old prices
select is(pg_temp.price() ->> 'old_estimate', null, 'a first search has no old price');
update public.watch_online_prices set status = 'ready', estimate = '{"value_cents":100}', checked_at = now() - interval '31 days' where key = 'k';
select is(pg_temp.price(0) -> 'old_estimate' ->> 'value_cents', '100', 'over the limit, the old price is returned');
select is(pg_temp.price(0) -> 'old_estimate' ->> 'priced_on', to_char((now() - interval '31 days') at time zone 'UTC', 'YYYY-MM-DD'), 'with its date');
select is(pg_temp.price() -> 'old_estimate' ->> 'value_cents', '100', 'the search that refreshes it gets it');
select results_eq($$select p ->> 'status', p -> 'old_estimate' ->> 'value_cents' from pg_temp.price() p$$, $$values ('pending', '100')$$, 'so does a person who waits');
update public.watch_online_prices set status = 'failed' where key = 'k';
select results_eq($$select p ->> 'status', p -> 'old_estimate' ->> 'value_cents' from pg_temp.price() p$$, $$values ('none', '100')$$, 'and a person who asks after it failed');
update public.watch_online_prices set checked_at = now() - interval '181 days' where key = 'k';
select is(pg_temp.price() ->> 'old_estimate', null, 'after half a year it is dropped');

-- Access
select has_column('public', 'ebay_version_prices', 'dial_color', 'a version keeps the color its sellers name');
set local role authenticated;
select throws_ok('select report from public.watch_online_prices', '42501', null, 'clients read a report only through watch-price');
select throws_ok($$update public.watch_online_prices set report = '{}'$$, '42501', null, 'clients cannot change a report');
select throws_ok('select public.take_ebay_call(false)', '42501', null, 'clients cannot use up calls');
select throws_ok('select * from public.ebay_version_prices', '42501', null, 'clients cannot read version prices');
select throws_ok('select * from private.ebay_calls', '42501', null, 'clients cannot read the count');
select throws_ok('select * from private.ebay_budget', '42501', null, 'clients cannot read the budget');
reset role;

select * from finish();
rollback;
