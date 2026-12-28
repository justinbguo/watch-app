-- TB-16: invite-gate snapshot, comment projection, and locked-preview comment reads.
-- Feed unlock stays server-owned: three accepted invites set profiles.feed_unlocked_at.

-- Locked collectors can read the same 3 preview posts that get_feed returns.
create or replace function public.feed_preview_post_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select fp.id
  from public.feed_posts fp
  where fp.author_id <> (select auth.uid())
    and not exists (
      select 1 from public.user_blocks b
      where (b.blocker_id = (select auth.uid()) and b.blocked_id = fp.author_id)
         or (b.blocker_id = fp.author_id and b.blocked_id = (select auth.uid()))
    )
  order by fp.created_at desc, fp.id desc
  limit 3;
$$;

revoke all on function public.feed_preview_post_ids() from public, anon;
grant execute on function public.feed_preview_post_ids() to authenticated;

drop policy if exists feed_comments_select_visible on public.feed_comments;
create policy feed_comments_select_visible
on public.feed_comments
for select
to authenticated
using (
  (select auth.uid()) = author_id
  or (
    not public.is_blocked(author_id)
    and public.comment_parent_is_visible(parent_id)
    and exists (
      select 1 from public.feed_posts fp
      where fp.id = feed_comments.post_id
        and (
          fp.author_id = (select auth.uid())
          or (
            not public.is_blocked(fp.author_id)
            and (
              public.feed_is_unlocked((select auth.uid()))
              or fp.id in (select public.feed_preview_post_ids())
            )
          )
        )
    )
  )
);

-- ---------------------------------------------------------------------------
-- Caller's invite code, accepted friends, and server unlock state
-- ---------------------------------------------------------------------------

create or replace function public.get_invite_gate()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_profile public.profiles;
  v_invitees jsonb;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select * into v_profile from public.profiles where id = v_uid;
  if v_profile.id is null then
    raise exception 'profile_not_found' using errcode = 'P0002';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'invitee_id', i.invitee_id,
        'display_name', coalesce(p.display_name, 'Collector'),
        'handle', p.handle,
        'accepted_at', i.accepted_at
      )
      order by i.accepted_at, i.id
    ),
    '[]'::jsonb
  )
  into v_invitees
  from public.invites i
  left join public.profiles p on p.id = i.invitee_id
  where i.inviter_id = v_uid
    and i.status = 'accepted'
    and i.invitee_id is not null;

  return jsonb_build_object(
    'invite_code', v_profile.invite_code,
    'accepted_count', public.accepted_invite_count(v_uid),
    'feed_unlocked', public.feed_is_unlocked(v_uid),
    'feed_unlocked_at', v_profile.feed_unlocked_at,
    'invitees', v_invitees
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Comments for posts the caller can already see, including the locked preview
-- ---------------------------------------------------------------------------

create or replace function public.get_feed_comments(p_post_ids uuid[])
returns table (
  id uuid,
  post_id uuid,
  parent_id uuid,
  author_id uuid,
  author_display_name text,
  author_handle text,
  body text,
  like_count integer,
  liked_by_me boolean,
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
  v_unlocked boolean;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if p_post_ids is null or coalesce(array_length(p_post_ids, 1), 0) = 0 then
    return;
  end if;

  v_unlocked := public.feed_is_unlocked(v_uid);

  return query
  select
    c.id,
    c.post_id,
    c.parent_id,
    c.author_id,
    coalesce(p.display_name, 'Collector') as author_display_name,
    p.handle as author_handle,
    c.body,
    c.like_count,
    exists (
      select 1 from public.feed_comment_likes l
      where l.comment_id = c.id and l.user_id = v_uid
    ) as liked_by_me,
    c.created_at,
    c.updated_at
  from public.feed_comments c
  join public.profiles p on p.id = c.author_id
  join public.feed_posts fp on fp.id = c.post_id
  where c.post_id = any(p_post_ids)
    and not exists (
      select 1 from public.user_blocks b
      where (b.blocker_id = v_uid and b.blocked_id = c.author_id)
         or (b.blocker_id = c.author_id and b.blocked_id = v_uid)
    )
    and (
      c.parent_id is null
      or exists (
        select 1 from public.feed_comments parent
        where parent.id = c.parent_id
          and not exists (
            select 1 from public.user_blocks b
            where (b.blocker_id = v_uid and b.blocked_id = parent.author_id)
               or (b.blocker_id = parent.author_id and b.blocked_id = v_uid)
          )
      )
    )
    and (
      fp.author_id = v_uid
      or (
        not public.is_blocked(fp.author_id)
        and (
          v_unlocked
          or fp.id in (select public.feed_preview_post_ids())
        )
      )
    )
  order by c.created_at asc, c.id asc;
end;
$$;

revoke all on function public.get_invite_gate() from public, anon;
revoke all on function public.get_feed_comments(uuid[]) from public, anon;
grant execute on function public.get_invite_gate() to authenticated;
grant execute on function public.get_feed_comments(uuid[]) to authenticated;
