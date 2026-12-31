-- Fixes web lookup quota counting, scan limit fallbacks, events insert RLS, and free eBay price quota accounting.

-- Partial index matching reserve_web_lookup's monthly active-lookup count.
create index if not exists ai_calls_lookup_active_idx
  on public.ai_calls (created_at)
  where kind = 'lookup' and status in ('ok', 'pending');

-- Count only successful lookups and recent in-flight ones, so failed or abandoned calls do not burn the monthly cap.
create or replace function public.reserve_web_lookup(p_user_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limit integer := coalesce(
    (select value from private.ai_limit_settings where name = 'web_lookup_month'),
    1000
  );
  v_call_id uuid;
begin
  -- The budget check also locks, so two people never both take the last search.
  if private.is_ai_budget_spent('lookup') then
    return null;
  end if;
  if (
    select count(*) from public.ai_calls
    where kind = 'lookup'
      and created_at >= date_trunc('month', now(), 'UTC')
      and (status = 'ok' or (status = 'pending' and created_at > now() - interval '5 minutes'))
  ) >= v_limit then
    return null;
  end if;

  insert into public.ai_calls (user_id, provider, model, status, kind)
  values (p_user_id, 'google', 'web-detection', 'pending', 'lookup')
  returning id into v_call_id;
  return v_call_id;
end;
$$;

revoke all on function public.reserve_web_lookup(uuid) from public, anon, authenticated;
grant execute on function public.reserve_web_lookup(uuid) to service_role;

-- A free eBay-only price lookup counts as a fifth of a paid one. It must not use up the paid quota,
-- and one account must not use up the shared daily eBay calls.
create or replace function private.ai_calls_used_24h(p_user_id uuid, p_kind text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select (
    count(*) filter (where not is_free) + count(*) filter (where is_free) / 5
  )::integer
  from (
    select p_kind = 'price' and status = 'ok' and coalesce(cost_usd, 0) = 0 as is_free
    from public.ai_calls
    where user_id = p_user_id
      and kind = p_kind
      and created_at >= now() - interval '24 hours'
      and (status = 'ok' or (status = 'pending' and created_at > now() - interval '5 minutes'))
  ) calls;
$$;

revoke all on function private.ai_calls_used_24h(uuid, text) from public, anon, authenticated;

-- Coalesce missing rows in private.ai_limit_settings so a deleted setting cannot turn the limit into NULL.
create or replace function public.reserve_ai_scan_slot(
  p_user_id uuid,
  p_provider text,
  p_model text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limit integer := case
    when private.has_paid_entitlement(p_user_id)
      then coalesce((select value from private.ai_limit_settings where name = 'scan_paid'), 50)
    else coalesce((select value from private.ai_limit_settings where name = 'scan_free'), 5)
  end;
  v_used integer;
  v_call_id uuid;
begin
  perform pg_advisory_xact_lock(hashtext('ai_quota:' || p_user_id::text));
  v_used := private.ai_calls_used_24h(p_user_id, 'scan');

  if v_used >= v_limit then
    insert into public.ai_calls (user_id, provider, model, status, error_code)
    values (p_user_id, 'quota', 'none', 'quota_exceeded', 'rate_limited');

    return jsonb_build_object(
      'allowed', false,
      'limit_24h', v_limit,
      'remaining_24h', 0
    );
  end if;

  if private.is_ai_budget_spent('scan') then
    return jsonb_build_object('allowed', false, 'reason', 'budget', 'limit_24h', v_limit);
  end if;

  insert into public.ai_calls (user_id, provider, model, status)
  values (p_user_id, p_provider, p_model, 'pending')
  returning id into v_call_id;

  return jsonb_build_object(
    'allowed', true,
    'call_id', v_call_id,
    'limit_24h', v_limit,
    'remaining_24h', greatest(0, v_limit - v_used - 1)
  );
end;
$$;

revoke all on function public.reserve_ai_scan_slot(uuid, text, text) from public, anon, authenticated;
grant execute on function public.reserve_ai_scan_slot(uuid, text, text) to service_role;

-- Read scan limits from private.ai_limit_settings (with fallbacks) so entitlement summaries stay in sync with reserve_ai_scan_slot.
create or replace function public.get_my_entitlement_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_ent public.entitlements;
  v_paid boolean;
  v_owned integer;
  v_ai_used integer;
  v_ai_limit integer;
  v_invites integer;
  v_feed_unlocked boolean;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select * into v_ent from public.entitlements where user_id = v_uid;
  v_paid := private.has_paid_entitlement(v_uid);

  select count(*)::integer into v_owned
  from public.watches where user_id = v_uid;

  v_ai_used := private.ai_calls_used_24h(v_uid, 'scan');
  v_ai_limit := case
    when v_paid
      then coalesce((select value from private.ai_limit_settings where name = 'scan_paid'), 50)
    else coalesce((select value from private.ai_limit_settings where name = 'scan_free'), 5)
  end;
  v_invites := public.accepted_invite_count(v_uid);
  v_feed_unlocked := public.feed_is_unlocked(v_uid);

  return jsonb_build_object(
    'user_id', v_uid,
    'tier', coalesce(v_ent.tier, 'free'),
    'plan', coalesce(v_ent.plan, 'free'),
    'offer', coalesce(v_ent.offer, 'list_price'),
    'status', coalesce(v_ent.status, 'active'),
    'product_id', v_ent.product_id,
    'expires_at', v_ent.expires_at,
    'trial_ends_at', v_ent.trial_ends_at,
    'source', coalesce(v_ent.source, 'system'),
    'watch_limit', case when v_paid then null else 3 end,
    'owned_watch_count', v_owned,
    'can_add_watch', (v_paid or v_owned < 3),
    'accepted_invite_count', v_invites,
    'feed_unlocked', v_feed_unlocked,
    'ai_scans_used_24h', v_ai_used,
    'ai_scans_limit_24h', v_ai_limit,
    'ai_scans_remaining_24h', greatest(0, v_ai_limit - v_ai_used)
  );
end;
$$;

revoke all on function public.get_my_entitlement_summary() from public, anon;
grant execute on function public.get_my_entitlement_summary() to authenticated;

-- Authenticated clients must only insert events attributed to themselves; server-side functions bypass RLS.
drop policy if exists events_insert_own on public.events;
create policy events_insert_own
on public.events
for insert
to authenticated
with check ((select auth.uid()) = user_id);
