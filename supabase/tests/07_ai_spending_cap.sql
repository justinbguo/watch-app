begin;
select plan(15);

insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
values ('77777777-7777-7777-7777-777777777771', 'authenticated', 'authenticated', 'ivy@example.com', '{"display_name":"Ivy"}'::jsonb, now(), now());
-- Rolled back at the end. Other rows from today would count toward the cap.
delete from public.ai_calls;
delete from public.events where name like 'ai_spend_%';

create function pg_temp.scan() returns jsonb language sql as $$
  select public.reserve_ai_scan_slot('77777777-7777-7777-7777-777777777771', 'openai', 'm');
$$;
create function pg_temp.price(p_key text) returns text language sql as $$
  select public.claim_watch_price('77777777-7777-7777-7777-777777777771', p_key,
    '{"brand":"Timex","name":"T80","case_material":"steel"}', 'm', 10) ->> 'status';
$$;
create function pg_temp.picture(p_key text) returns text language sql as $$
  select public.claim_watch_artwork('77777777-7777-7777-7777-777777777771', p_key,
    jsonb_build_object('model_id', (select id from public.watch_models order by id limit 1), 'dial_color', 'black',
      'case_material', 'steel', 'bezel_type', 'smooth', 'strap_type', 'resin'), 'm', 5) ->> 'status';
$$;
create function pg_temp.spend(p_usd numeric, p_at timestamptz default now()) returns void language sql as $$
  insert into public.ai_calls (provider, model, status, kind, cost_usd, created_at) values ('openai', 'm', 'ok', 'price', p_usd, p_at);
$$;
create function pg_temp.told(p_name text) returns integer language sql as $$
  select count(*)::integer from public.events where name = p_name;
$$;

select results_eq('select daily_usd, alert_usd from private.ai_budget', 'values (10.00, 5.00)', 'the cap is $10 with an alert at $5');
select pg_temp.spend(50, date_trunc('day', now(), 'UTC') - interval '1 second');
select is(pg_temp.scan() ->> 'allowed', 'true', 'yesterday does not count');
select is(pg_temp.told('ai_spend_alert'), 0, 'no alert while spending is low');

select is(pg_temp.price('ready'), 'claimed', 'a price is searched under the cap');
update public.watch_online_prices set status = 'ready', estimate = '{"value_cents":100}', checked_at = now() where key = 'ready';
select pg_temp.spend(6);
select is(pg_temp.scan() ->> 'allowed', 'true', 'past the alert, scans go on');
select pg_temp.scan();
select is(pg_temp.told('ai_spend_alert'), 1, 'the alert is recorded once a day');

-- 3.90 more leaves too little for a price search: calls still running count at their usual cost.
select pg_temp.spend(3.87);
select is(pg_temp.price('new'), 'capped', 'a call that would pass the cap is stopped');
select is(pg_temp.scan() ->> 'allowed', 'true', 'a cheaper one still fits');
select pg_temp.spend(1);
select is(pg_temp.scan() ->> 'reason', 'budget', 'at the cap, scans stop');
select is(pg_temp.picture('new'), 'capped', 'and pictures');
select is(pg_temp.price('ready'), 'ready', 'a saved price is still served');
select is(pg_temp.told('ai_spend_paused'), 1, 'the pause is recorded once a day');

update private.ai_budget set daily_usd = 20;
select is(pg_temp.scan() ->> 'allowed', 'true', 'raising the cap starts scans again');

set local role authenticated;
select throws_ok('select * from private.ai_budget', '42501', null, 'clients cannot read the cap');
select throws_ok($$select private.is_ai_budget_spent('scan')$$, '42501', null, 'clients cannot call the check');
reset role;

select * from finish();
rollback;
