-- TB-17: tighten 1:1 messaging RLS, hide blocked threads, validate reports,
-- publish thread rows for Realtime, and expose get_thread_messages.

-- ---------------------------------------------------------------------------
-- Participant helper. Security definer so policies can ask without recursion.
-- ---------------------------------------------------------------------------

create or replace function public.can_access_thread(p_thread_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.message_threads t
    where t.id = p_thread_id
      and (
        (
          t.participant_low_id = (select auth.uid())
          and not public.is_blocked(t.participant_high_id)
        ) or (
          t.participant_high_id = (select auth.uid())
          and not public.is_blocked(t.participant_low_id)
        )
      )
  );
$$;

revoke all on function public.can_access_thread(uuid) from public, anon;
grant execute on function public.can_access_thread(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Replica identity so Realtime can authorize UPDATE / DELETE payloads
-- ---------------------------------------------------------------------------

alter table public.message_threads replica identity full;
alter table public.direct_messages replica identity full;
alter table public.message_reactions replica identity full;

-- ---------------------------------------------------------------------------
-- Tightened messaging policies: participants only, and not while blocked
-- ---------------------------------------------------------------------------

drop policy if exists message_threads_select_participant on public.message_threads;
create policy message_threads_select_participant
on public.message_threads
for select
to authenticated
using (public.can_access_thread(id));

drop policy if exists direct_messages_select_participant on public.direct_messages;
create policy direct_messages_select_participant
on public.direct_messages
for select
to authenticated
using (public.can_access_thread(thread_id));

drop policy if exists direct_messages_insert_participant on public.direct_messages;
create policy direct_messages_insert_participant
on public.direct_messages
for insert
to authenticated
with check (
  (select auth.uid()) = sender_id
  and public.can_access_thread(thread_id)
);

drop policy if exists message_reactions_select_participant on public.message_reactions;
create policy message_reactions_select_participant
on public.message_reactions
for select
to authenticated
using (
  exists (
    select 1
    from public.direct_messages m
    where m.id = message_reactions.message_id
      and public.can_access_thread(m.thread_id)
  )
);

drop policy if exists message_reactions_insert_participant on public.message_reactions;
create policy message_reactions_insert_participant
on public.message_reactions
for insert
to authenticated
with check (
  (select auth.uid()) = user_id
  and exists (
    select 1
    from public.direct_messages m
    where m.id = message_reactions.message_id
      and public.can_access_thread(m.thread_id)
  )
);

drop policy if exists message_reactions_update_own on public.message_reactions;
create policy message_reactions_update_own
on public.message_reactions
for update
to authenticated
using (
  (select auth.uid()) = user_id
  and exists (
    select 1
    from public.direct_messages m
    where m.id = message_reactions.message_id
      and public.can_access_thread(m.thread_id)
  )
)
with check (
  (select auth.uid()) = user_id
  and exists (
    select 1
    from public.direct_messages m
    where m.id = message_reactions.message_id
      and public.can_access_thread(m.thread_id)
  )
);

drop policy if exists message_reactions_delete_own on public.message_reactions;
create policy message_reactions_delete_own
on public.message_reactions
for delete
to authenticated
using (
  (select auth.uid()) = user_id
  and exists (
    select 1
    from public.direct_messages m
    where m.id = message_reactions.message_id
      and public.can_access_thread(m.thread_id)
  )
);

-- Writes go through RPCs. Keep SELECT so Realtime can deliver rows.
revoke insert on public.direct_messages from authenticated;
revoke insert, delete on public.message_reactions from authenticated;
revoke update (emoji) on public.message_reactions from authenticated;

-- ---------------------------------------------------------------------------
-- Reports: the reporter must be able to see the target, and cannot report self
-- ---------------------------------------------------------------------------

create or replace function public.can_report_target(p_target_type text, p_target_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null or p_target_id is null then
    return false;
  end if;

  if p_target_type = 'post' then
    return exists (
      select 1
      from public.feed_posts fp
      where fp.id = p_target_id
        and fp.author_id <> v_uid
        and not public.is_blocked(fp.author_id)
        and (
          public.feed_is_unlocked(v_uid)
          or fp.id in (select public.feed_preview_post_ids())
        )
    );
  end if;

  if p_target_type = 'comment' then
    return exists (
      select 1
      from public.feed_comments c
      join public.feed_posts fp on fp.id = c.post_id
      where c.id = p_target_id
        and c.author_id <> v_uid
        and not public.is_blocked(c.author_id)
        and not public.is_blocked(fp.author_id)
        and (
          fp.author_id = v_uid
          or public.feed_is_unlocked(v_uid)
          or fp.id in (select public.feed_preview_post_ids())
        )
    );
  end if;

  if p_target_type = 'message' then
    return exists (
      select 1
      from public.direct_messages m
      join public.message_threads t on t.id = m.thread_id
      where m.id = p_target_id
        and m.sender_id <> v_uid
        and (t.participant_low_id = v_uid or t.participant_high_id = v_uid)
    );
  end if;

  if p_target_type = 'profile' then
    return p_target_id <> v_uid
      and exists (select 1 from public.profiles p where p.id = p_target_id);
  end if;

  return false;
end;
$$;

revoke all on function public.can_report_target(text, uuid) from public, anon;
grant execute on function public.can_report_target(text, uuid) to authenticated;

drop policy if exists content_reports_insert_own on public.content_reports;
create policy content_reports_insert_own
on public.content_reports
for insert
to authenticated
with check (
  (select auth.uid()) = reporter_id
  and public.can_report_target(target_type, target_id)
);

-- ---------------------------------------------------------------------------
-- Messaging RPCs: block checks, definer writes, inbox hides blocked peers
-- ---------------------------------------------------------------------------

create or replace function public.open_or_create_thread(
  p_other_user_id uuid,
  p_watch_context jsonb default null
)
returns public.message_threads
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_low uuid;
  v_high uuid;
  v_thread public.message_threads;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if p_other_user_id is null or p_other_user_id = v_uid then
    raise exception 'cannot_message_self' using errcode = 'P0001';
  end if;

  if not exists (select 1 from public.profiles where id = p_other_user_id) then
    raise exception 'collector_not_found' using errcode = 'P0002';
  end if;

  if public.is_blocked(p_other_user_id) then
    raise exception 'user_blocked' using errcode = '42501';
  end if;

  v_low := least(v_uid, p_other_user_id);
  v_high := greatest(v_uid, p_other_user_id);

  insert into public.message_threads (participant_low_id, participant_high_id, watch_context)
  values (v_low, v_high, p_watch_context)
  on conflict (participant_low_id, participant_high_id) do update
    set updated_at = now(),
        watch_context = coalesce(public.message_threads.watch_context, excluded.watch_context)
  returning * into v_thread;

  return v_thread;
end;
$$;

create or replace function public.send_direct_message(p_thread_id uuid, p_body text)
returns public.direct_messages
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_body text := btrim(coalesce(p_body, ''));
  v_message public.direct_messages;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if char_length(v_body) < 1 or char_length(v_body) > 2000 then
    raise exception 'invalid_message_body' using errcode = 'P0001';
  end if;

  if not public.can_access_thread(p_thread_id) then
    raise exception 'thread_not_found' using errcode = 'P0002';
  end if;

  insert into public.direct_messages (thread_id, sender_id, body)
  values (p_thread_id, v_uid, v_body)
  returning * into v_message;

  return v_message;
end;
$$;

create or replace function public.mark_thread_read(p_thread_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if not public.can_access_thread(p_thread_id) then
    raise exception 'thread_not_found' using errcode = 'P0002';
  end if;

  update public.message_threads
  set participant_low_unread_count = case
        when participant_low_id = v_uid then 0
        else participant_low_unread_count
      end,
      participant_high_unread_count = case
        when participant_high_id = v_uid then 0
        else participant_high_unread_count
      end
  where id = p_thread_id
    and (participant_low_id = v_uid or participant_high_id = v_uid);
end;
$$;

create or replace function public.toggle_message_reaction(p_message_id uuid, p_emoji text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_emoji text := btrim(coalesce(p_emoji, ''));
  v_thread_id uuid;
  v_existing text;
  v_reactions jsonb;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if char_length(v_emoji) < 1 or char_length(v_emoji) > 16 then
    raise exception 'invalid_reaction' using errcode = 'P0001';
  end if;

  select m.thread_id into v_thread_id
  from public.direct_messages m
  where m.id = p_message_id;

  if v_thread_id is null or not public.can_access_thread(v_thread_id) then
    raise exception 'message_not_found' using errcode = 'P0002';
  end if;

  select emoji into v_existing
  from public.message_reactions
  where message_id = p_message_id and user_id = v_uid;

  if v_existing = v_emoji then
    delete from public.message_reactions
    where message_id = p_message_id and user_id = v_uid;
  else
    insert into public.message_reactions (message_id, user_id, emoji)
    values (p_message_id, v_uid, v_emoji)
    on conflict (message_id, user_id) do update
      set emoji = excluded.emoji;
  end if;

  select coalesce(jsonb_object_agg(user_id::text, emoji), '{}'::jsonb)
  into v_reactions
  from public.message_reactions
  where message_id = p_message_id;

  return v_reactions;
end;
$$;

create or replace function public.get_inbox_threads(
  p_limit integer default 30,
  p_cursor_at timestamptz default null
)
returns table (
  id uuid,
  peer_id uuid,
  peer_display_name text,
  peer_handle text,
  peer_avatar_url text,
  watch_context jsonb,
  unread_count integer,
  last_message_preview text,
  last_message_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_limit integer := least(greatest(coalesce(p_limit, 30), 1), 100);
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  return query
  select
    t.id,
    peer.id as peer_id,
    coalesce(peer.display_name, 'Collector') as peer_display_name,
    peer.handle as peer_handle,
    peer.avatar_url as peer_avatar_url,
    t.watch_context,
    case
      when t.participant_low_id = v_uid then t.participant_low_unread_count
      else t.participant_high_unread_count
    end as unread_count,
    t.last_message_preview,
    t.last_message_at,
    t.created_at,
    t.updated_at
  from public.message_threads t
  join public.profiles peer
    on peer.id = case
      when t.participant_low_id = v_uid then t.participant_high_id
      else t.participant_low_id
    end
  where (t.participant_low_id = v_uid or t.participant_high_id = v_uid)
    and not public.is_blocked(peer.id)
    and (p_cursor_at is null or t.last_message_at < p_cursor_at)
  order by t.last_message_at desc
  limit v_limit;
end;
$$;

create or replace function public.get_thread_messages(
  p_thread_id uuid,
  p_limit integer default 50,
  p_cursor_at timestamptz default null,
  p_cursor_id uuid default null
)
returns table (
  id uuid,
  thread_id uuid,
  sender_id uuid,
  body text,
  created_at timestamptz,
  reactions jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 200);
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if not public.can_access_thread(p_thread_id) then
    raise exception 'thread_not_found' using errcode = 'P0002';
  end if;

  return query
  select
    m.id,
    m.thread_id,
    m.sender_id,
    m.body,
    m.created_at,
    coalesce(
      (
        select jsonb_object_agg(r.user_id::text, r.emoji)
        from public.message_reactions r
        where r.message_id = m.id
      ),
      '{}'::jsonb
    ) as reactions
  from public.direct_messages m
  where m.thread_id = p_thread_id
    and (
      p_cursor_at is null
      or (m.created_at, m.id) < (p_cursor_at, coalesce(p_cursor_id, '00000000-0000-0000-0000-000000000000'::uuid))
    )
  order by m.created_at desc, m.id desc
  limit v_limit;
end;
$$;

revoke all on function public.open_or_create_thread(uuid, jsonb) from public, anon;
revoke all on function public.send_direct_message(uuid, text) from public, anon;
revoke all on function public.mark_thread_read(uuid) from public, anon;
revoke all on function public.toggle_message_reaction(uuid, text) from public, anon;
revoke all on function public.get_inbox_threads(integer, timestamptz) from public, anon;
revoke all on function public.get_thread_messages(uuid, integer, timestamptz, uuid) from public, anon;

grant execute on function public.open_or_create_thread(uuid, jsonb) to authenticated;
grant execute on function public.send_direct_message(uuid, text) to authenticated;
grant execute on function public.mark_thread_read(uuid) to authenticated;
grant execute on function public.toggle_message_reaction(uuid, text) to authenticated;
grant execute on function public.get_inbox_threads(integer, timestamptz) to authenticated;
grant execute on function public.get_thread_messages(uuid, integer, timestamptz, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Realtime: inbox unread needs message_threads as well as messages
-- ---------------------------------------------------------------------------

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'message_threads'
    ) then
      alter publication supabase_realtime add table public.message_threads;
    end if;
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'direct_messages'
    ) then
      alter publication supabase_realtime add table public.direct_messages;
    end if;
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'message_reactions'
    ) then
      alter publication supabase_realtime add table public.message_reactions;
    end if;
  end if;
end;
$$;
