-- Moves the photo-scan limits out of the function, so a test environment can raise them without a code change.
-- Production keeps 5 (free) and 50 (paid). Staging raises them with supabase/scripts/staging-scan-limit.sql.

create table private.ai_limit_settings (
  name text primary key,
  value integer not null check (value > 0)
);

insert into private.ai_limit_settings (name, value) values
  ('scan_free', 5),
  ('scan_paid', 50);

revoke all on table private.ai_limit_settings from public, anon, authenticated;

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
      then (select value from private.ai_limit_settings where name = 'scan_paid')
    else (select value from private.ai_limit_settings where name = 'scan_free')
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
