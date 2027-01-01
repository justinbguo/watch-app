-- What was asked, answered and read after a scan. Rows are only ever added, so an
-- earlier answer survives a later one. watch_scans holds the current answer.

-- The app sends the photo again with each answer. The hash ties it to this scan, so one
-- scan cannot be used to read other photos. Null on scans from before this migration.
alter table public.watch_scans add column source_sha256 text;

create table public.watch_scan_evidence (
  id bigint generated always as identity primary key,
  scan_id uuid not null references public.watch_scans (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  -- follow_up: one more read started. question: what the AI asked. answer: what the person said.
  -- match: the answer before and after a read. reference: a version the person gave.
  kind text not null check (kind in ('follow_up', 'question', 'answer', 'match', 'reference')),
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index watch_scan_evidence_scan_idx on public.watch_scan_evidence (scan_id, id);
create index watch_scan_evidence_user_idx on public.watch_scan_evidence (user_id);

alter table public.watch_scan_evidence enable row level security;

create policy watch_scan_evidence_select_own
  on public.watch_scan_evidence
  for select
  to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.watch_scan_evidence from public, anon, authenticated, service_role;
grant select on public.watch_scan_evidence to authenticated;
-- No update or delete, even for the server. Rows leave only with their scan or account.
grant select, insert on public.watch_scan_evidence to service_role;

-- Three questions need four reads. Two more allow for dropped connections.
-- A follow-up shares the `look` kind, so it counts toward the daily spend cap and never
-- uses up a person's scans.
create function public.reserve_scan_follow_up(p_user_id uuid, p_scan_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_call_id uuid;
begin
  perform 1 from public.watch_scans s
  where s.id = p_scan_id and s.user_id = p_user_id
    and s.source_sha256 is not null
    and s.created_at > now() - interval '24 hours'
  for update;
  if not found then
    return jsonb_build_object('status', 'not_found');
  end if;

  if (select count(*) from public.watch_scan_evidence e
      where e.scan_id = p_scan_id and e.kind = 'follow_up') >= 6 then
    return jsonb_build_object('status', 'used_up');
  end if;

  if private.is_ai_budget_spent('look') then
    return jsonb_build_object('status', 'capped');
  end if;

  insert into public.ai_calls (user_id, provider, model, status, kind)
  values (p_user_id, 'pending', 'follow-up', 'pending', 'look')
  returning id into v_call_id;
  insert into public.watch_scan_evidence (scan_id, user_id, kind, detail)
  values (p_scan_id, p_user_id, 'follow_up', jsonb_build_object('call_id', v_call_id));
  return jsonb_build_object('status', 'ok', 'call_id', v_call_id);
end;
$$;

revoke all on function public.reserve_scan_follow_up(uuid, uuid) from public, anon, authenticated;
grant execute on function public.reserve_scan_follow_up(uuid, uuid) to service_role;

-- Returns how well the reference is known:
--   unknown         the person cleared it
--   user_confirmed  the person typed it or picked a suggestion
--   supported       the phone read it in a photo of the watch
-- The phone reports the source, so neither status is proof.
create function public.record_scan_reference(
  p_scan_id uuid,
  p_reference text,
  p_source text,
  p_model_id text default null
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_reference text := left(btrim(coalesce(p_reference, '')), 40);
  v_key text := lower(regexp_replace(v_reference, '[^A-Za-z0-9]', '', 'g'));
  v_status text;
begin
  if v_user is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if p_source is null or p_source not in ('typed', 'suggested', 'photo') then
    raise exception 'unknown source' using errcode = '22023';
  end if;
  perform 1 from public.watch_scans s where s.id = p_scan_id and s.user_id = v_user for update;
  if not found then
    raise exception 'scan not found' using errcode = 'P0002';
  end if;
  if (select count(*) from public.watch_scan_evidence e
      where e.scan_id = p_scan_id and e.kind = 'reference') >= 20 then
    raise exception 'too many references for one scan' using errcode = '54000';
  end if;

  v_status := case
    when v_key = '' then 'unknown'
    when p_source = 'photo' then 'supported'
    else 'user_confirmed'
  end;
  insert into public.watch_scan_evidence (scan_id, user_id, kind, detail)
  values (p_scan_id, v_user, 'reference', jsonb_build_object(
    'reference', v_reference,
    'source', p_source,
    'status', v_status,
    'model_id', left(p_model_id, 120),
    'in_catalog', v_key <> '' and exists (
      select 1 from public.watch_references r
      where r.model_id = p_model_id
        and lower(regexp_replace(r.reference_number, '[^A-Za-z0-9]', '', 'g')) = v_key
    )
  ));
  return v_status;
end;
$$;

revoke all on function public.record_scan_reference(uuid, text, text, text) from public, anon;
grant execute on function public.record_scan_reference(uuid, text, text, text) to authenticated, service_role;
