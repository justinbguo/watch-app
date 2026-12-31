-- Raise the Free owned-watch cap from 3 to 10. Paid plans stay unlimited.
-- Demo watches remain a client-only sample collection and never reach this table.

create or replace function private.enforce_watch_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owned integer;
begin
  if private.has_paid_entitlement(new.user_id) then
    return new;
  end if;

  -- Serialize concurrent inserts per collector to prevent racing past the cap.
  perform pg_advisory_xact_lock(hashtext('watch_cap:' || new.user_id::text));

  select count(*)::integer into v_owned
  from public.watches
  where user_id = new.user_id;

  if v_owned >= 10 then
    raise exception 'watch_limit_reached'
      using errcode = 'P0001',
            detail = 'Free tier is capped at 10 owned watches.';
  end if;

  return new;
end;
$$;

revoke all on function private.enforce_watch_limit() from public, anon, authenticated;

-- Keep me-entitlements in sync: it returns get_my_entitlement_summary() unchanged.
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
    'watch_limit', case when v_paid then null else 10 end,
    'owned_watch_count', v_owned,
    'can_add_watch', (v_paid or v_owned < 10),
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
