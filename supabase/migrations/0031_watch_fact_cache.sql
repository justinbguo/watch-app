-- Model stories are shared public knowledge, never scan photos or collector data.
create table public.watch_fact_cache (
  fact_key text primary key check (length(fact_key) between 3 and 240),
  brand text not null check (length(brand) between 1 and 100),
  model_name text not null check (length(model_name) between 1 and 160),
  model_id text references public.watch_models(id) on delete set null,
  status text not null check (status in ('pending', 'ready', 'unavailable')),
  fact_text text check (length(fact_text) between 1 and 240),
  origin text check (origin in ('reader', 'generated', 'curated')),
  ai_model text,
  source_url text,
  ai_call_id uuid references public.ai_calls(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null,
  check ((status = 'ready' and fact_text is not null and origin is not null)
    or (status <> 'ready' and fact_text is null))
);
alter table public.watch_fact_cache enable row level security;
revoke all on public.watch_fact_cache from public, anon, authenticated;
grant select, insert, update, delete on public.watch_fact_cache to service_role;
create policy watch_fact_service on public.watch_fact_cache for all to service_role using (true) with check (true);

alter table public.ai_calls drop constraint ai_calls_kind_check;
alter table public.ai_calls add constraint ai_calls_kind_check
  check (kind in ('scan', 'artwork', 'price', 'lookup', 'look', 'fact'));

create or replace function private.is_ai_budget_spent(p_kind text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day timestamptz := date_trunc('day', now(), 'UTC');
  v_usual jsonb := '{"scan": 0.005, "artwork": 0.02, "price": 0.06, "lookup": 0.0035, "look": 0.005, "fact": 0.005}';
  v_budget private.ai_budget;
  v_spent numeric;
begin
  perform pg_advisory_xact_lock(hashtext('ai_budget'));
  select * into strict v_budget from private.ai_budget;
  select coalesce(sum(coalesce(cost_usd, (v_usual ->> kind)::numeric)), 0) into v_spent
  from public.ai_calls
  where created_at >= v_day and status <> 'quota_exceeded';

  insert into public.events (name, properties)
  select level.name, jsonb_build_object('spent_usd', round(v_spent, 2)::text, 'cap_usd', v_budget.daily_usd::text)
  from (values
    ('ai_spend_alert', v_spent >= v_budget.alert_usd),
    ('ai_spend_paused', v_spent + (v_usual ->> p_kind)::numeric > v_budget.daily_usd)
  ) as level (name, is_reached)
  where level.is_reached
    and not exists (select 1 from public.events e where e.name = level.name and e.created_at >= v_day);

  return v_spent + (v_usual ->> p_kind)::numeric > v_budget.daily_usd;
end;
$$;

-- One short fact request per model at a time; all AI shares the existing daily cap.
create function public.claim_watch_fact(
  p_user_id uuid, p_key text, p_brand text, p_name text, p_model_id text, p_ai_model text
) returns uuid language plpgsql security definer set search_path = '' as $$
declare v_call_id uuid;
begin
  perform pg_advisory_xact_lock(hashtext('watch_fact:' || p_key));
  if exists (select 1 from public.watch_fact_cache where fact_key = p_key and expires_at > now()) then
    return null;
  end if;
  -- A scan is already quota checked; this additional bound also protects follow-ups.
  if (select count(*) from public.ai_calls where user_id = p_user_id and kind = 'fact'
      and created_at > now() - interval '24 hours') >= 20 then return null; end if;
  if private.is_ai_budget_spent('fact') then return null; end if;
  insert into public.ai_calls(user_id, provider, model, kind, status)
    values (p_user_id, 'pending', p_ai_model, 'fact', 'pending') returning id into v_call_id;
  insert into public.watch_fact_cache(fact_key, brand, model_name, model_id, status, ai_call_id, ai_model, expires_at)
    values (p_key, p_brand, p_name, p_model_id, 'pending', v_call_id, p_ai_model, now() + interval '30 seconds')
  on conflict (fact_key) do update set status = 'pending', fact_text = null, origin = null,
    source_url = null, ai_call_id = v_call_id, ai_model = p_ai_model, updated_at = now(),
    expires_at = now() + interval '30 seconds';
  return v_call_id;
end;
$$;
revoke all on function public.claim_watch_fact(uuid, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.claim_watch_fact(uuid, text, text, text, text, text) to service_role;

insert into public.watch_fact_cache(fact_key, brand, model_name, status, fact_text, origin, source_url, expires_at)
values ('timex|t80', 'Timex', 'T80', 'ready',
 'The T80 traces its digital roots to 1974, when Timex introduced its first LCD watch.', 'curated',
 'https://timex.com/blogs/the-timex-blog/get-back-to-the-future-with-the-timex-t80', 'infinity');
