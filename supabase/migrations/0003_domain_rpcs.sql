-- TimeBox atomic domain RPCs.
-- Every SECURITY DEFINER function pins search_path = '' and checks auth.uid().

-- ---------------------------------------------------------------------------
-- Handle availability
-- ---------------------------------------------------------------------------

create or replace function public.check_handle_available(p_handle text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_normalized text;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  v_normalized := lower(btrim(coalesce(p_handle, '')));
  if left(v_normalized, 1) <> '@' then
    v_normalized := '@' || v_normalized;
  end if;

  if v_normalized !~ '^@[a-z0-9._]{2,30}$' then
    return false;
  end if;

  return not exists (
    select 1 from public.profiles p
    where lower(p.handle) = v_normalized
      and p.id <> v_uid
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Invite redemption & server-enforced 3-friend Feed unlock
-- ---------------------------------------------------------------------------

create or replace function public.redeem_invite_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_code text;
  v_inviter record;
  v_invite_id uuid;
  v_accepted_count integer;
  v_newly_unlocked boolean := false;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  v_code := lower(btrim(coalesce(p_code, '')));
  v_code := replace(v_code, 'watchapp://invite/', '');
  if v_code = '' then
    raise exception 'empty_code' using errcode = 'P0001';
  end if;

  select id, display_name, invite_code, feed_unlocked_at
  into v_inviter
  from public.profiles
  where invite_code = v_code;

  if v_inviter.id is null then
    raise exception 'invalid_code' using errcode = 'P0002';
  end if;

  if v_inviter.id = v_uid then
    raise exception 'own_code' using errcode = 'P0001';
  end if;

  if exists (
    select 1 from public.invites
    where inviter_id = v_inviter.id and invitee_id = v_uid
  ) then
    raise exception 'already_redeemed' using errcode = 'P0001';
  end if;

  insert into public.invites (inviter_id, invitee_id, invite_code, status, accepted_at)
  values (v_inviter.id, v_uid, v_inviter.invite_code, 'accepted', now())
  returning id into v_invite_id;

  select count(*)::integer into v_accepted_count
  from public.invites
  where inviter_id = v_inviter.id
    and status = 'accepted'
    and invitee_id is not null;

  if v_accepted_count >= 3 and v_inviter.feed_unlocked_at is null then
    perform set_config('app.allow_protected_profile_update', 'on', true);
    update public.profiles
    set feed_unlocked_at = now()
    where id = v_inviter.id and feed_unlocked_at is null;
    v_newly_unlocked := true;
  end if;

  insert into public.events (user_id, name, properties)
  values (
    v_inviter.id,
    'referral_sent',
    jsonb_build_object('accepted_count', v_accepted_count, 'source', 'redeem')
  );

  if v_newly_unlocked then
    insert into public.events (user_id, name, properties)
    values (v_inviter.id, 'feed_unlocked', jsonb_build_object('accepted_count', v_accepted_count));
  end if;

  return jsonb_build_object(
    'invite_id', v_invite_id,
    'inviter_id', v_inviter.id,
    'inviter_display_name', coalesce(v_inviter.display_name, 'Collector'),
    'accepted_count', v_accepted_count,
    'feed_unlocked', (v_accepted_count >= 3 or v_inviter.feed_unlocked_at is not null)
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Public Collector Profile (zero price/cost/notes leakage)
-- ---------------------------------------------------------------------------

create or replace function public.get_collector_profile(p_target_user_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_profile record;
  v_summary record;
  v_watches jsonb;
  v_wishlist jsonb;
  v_wearing_today jsonb;
  v_followers integer;
  v_following integer;
  v_post_count integer;
  v_is_following boolean;
  v_rank integer;
  v_show_total boolean;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if p_target_user_id <> v_uid and exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = v_uid and b.blocked_id = p_target_user_id)
       or (b.blocker_id = p_target_user_id and b.blocked_id = v_uid)
  ) then
    return null;
  end if;

  select id, display_name, handle, avatar_url, bio, country_code, show_collection_value, created_at
  into v_profile
  from public.profiles
  where id = p_target_user_id;

  if v_profile.id is null then
    return null;
  end if;

  select watch_count, collection_value_cents
  into v_summary
  from private.collection_summaries
  where user_id = p_target_user_id;

  -- Project ONLY non-financial public showcase columns.
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', w.id,
      'brand', w.brand,
      'model', w.model,
      'reference', w.reference,
      'artwork_style', w.artwork_style,
      'catalog_id', w.catalog_id
    ) order by w.created_at desc
  ), '[]'::jsonb)
  into v_watches
  from public.watches w
  where w.user_id = p_target_user_id;

  -- Wishlist showcase: watches only, never target price or private notes.
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', wi.id,
      'brand', wi.brand,
      'model', wi.model,
      'reference', wi.reference,
      'artwork_style', wi.artwork_style,
      'catalog_id', wi.catalog_id
    ) order by wi.rank asc, wi.created_at asc
  ), '[]'::jsonb)
  into v_wishlist
  from public.wishlist_items wi
  where wi.user_id = p_target_user_id;

  select jsonb_build_object(
    'id', w.id,
    'brand', w.brand,
    'model', w.model,
    'reference', w.reference,
    'artwork_style', w.artwork_style
  )
  into v_wearing_today
  from public.wear_logs wl
  join public.watches w on w.id = wl.watch_id
  where wl.user_id = p_target_user_id
    and wl.worn_on = current_date
  order by wl.created_at desc
  limit 1;

  select count(*)::integer into v_followers
  from public.follows f
  where f.followee_id = p_target_user_id
    and not exists (
      select 1 from public.user_blocks b
      where (b.blocker_id = v_uid and b.blocked_id = f.follower_id)
         or (b.blocker_id = f.follower_id and b.blocked_id = v_uid)
    );

  select count(*)::integer into v_following
  from public.follows f
  where f.follower_id = p_target_user_id
    and not exists (
      select 1 from public.user_blocks b
      where (b.blocker_id = v_uid and b.blocked_id = f.followee_id)
         or (b.blocker_id = f.followee_id and b.blocked_id = v_uid)
    );

  select count(*)::integer into v_post_count
  from public.feed_posts fp
  where fp.author_id = p_target_user_id;

  select exists (
    select 1 from public.follows
    where follower_id = v_uid and followee_id = p_target_user_id
  ) into v_is_following;

  v_show_total := (v_profile.show_collection_value or p_target_user_id = v_uid)
    and coalesce(v_summary.watch_count, 0) > 0;

  if v_profile.show_collection_value and coalesce(v_summary.watch_count, 0) > 0 then
    select (count(*) + 1)::integer into v_rank
    from private.collection_summaries cs
    join public.profiles p on p.id = cs.user_id
    where p.show_collection_value = true
      and p.country_code = v_profile.country_code
      and cs.watch_count > 0
      and (
        cs.collection_value_cents > v_summary.collection_value_cents
        or (
          cs.collection_value_cents = v_summary.collection_value_cents
          and cs.user_id < p_target_user_id
        )
      );
  else
    v_rank := null;
  end if;

  return jsonb_build_object(
    'id', v_profile.id,
    'display_name', coalesce(v_profile.display_name, 'Collector'),
    'handle', v_profile.handle,
    'avatar_url', v_profile.avatar_url,
    'bio', v_profile.bio,
    'country_code', v_profile.country_code,
    'show_collection_value', v_profile.show_collection_value,
    'watch_count', coalesce(v_summary.watch_count, 0),
    'collection_value_cents', case when v_show_total then coalesce(v_summary.collection_value_cents, 0) else null end,
    'rank', v_rank,
    'follower_count', v_followers,
    'following_count', v_following,
    'post_count', v_post_count,
    'is_following', v_is_following,
    'wearing_today', v_wearing_today,
    'watches', v_watches,
    'wishlist', v_wishlist
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Leaderboard & U.S. Rank (keyset-paginated over private.collection_summaries)
-- ---------------------------------------------------------------------------

create or replace function public.get_leaderboard(
  p_country_code text default 'US',
  p_limit integer default 50,
  p_cursor_value_cents bigint default null,
  p_cursor_user_id uuid default null
)
returns table (
  user_id uuid,
  display_name text,
  handle text,
  avatar_url text,
  collection_value_cents bigint,
  watch_count integer,
  rank integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  return query
  with ranked as (
    select
      p.id as user_id,
      coalesce(p.display_name, 'Collector') as display_name,
      p.handle,
      p.avatar_url,
      cs.collection_value_cents,
      cs.watch_count,
      row_number() over (order by cs.collection_value_cents desc, p.id asc)::integer as rank
    from private.collection_summaries cs
    join public.profiles p on p.id = cs.user_id
    where p.show_collection_value = true
      and p.country_code = coalesce(nullif(upper(btrim(p_country_code)), ''), 'US')
      and cs.watch_count > 0
      and not exists (
        select 1 from public.user_blocks b
        where (b.blocker_id = v_uid and b.blocked_id = p.id)
           or (b.blocker_id = p.id and b.blocked_id = v_uid)
      )
  )
  select
    r.user_id,
    r.display_name,
    r.handle,
    r.avatar_url,
    r.collection_value_cents,
    r.watch_count,
    r.rank
  from ranked r
  where (
    p_cursor_value_cents is null
    or r.collection_value_cents < p_cursor_value_cents
    or (r.collection_value_cents = p_cursor_value_cents and r.user_id > p_cursor_user_id)
  )
  order by r.collection_value_cents desc, r.user_id asc
  limit v_limit;
end;
$$;

create or replace function public.get_my_rank(p_country_code text default 'US')
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_country text := coalesce(nullif(upper(btrim(p_country_code)), ''), 'US');
  v_show boolean;
  v_watch_count integer;
  v_value_cents bigint;
  v_rank integer;
  v_total integer;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select p.show_collection_value, coalesce(cs.watch_count, 0), coalesce(cs.collection_value_cents, 0)
  into v_show, v_watch_count, v_value_cents
  from public.profiles p
  left join private.collection_summaries cs on cs.user_id = p.id
  where p.id = v_uid;

  select count(*)::integer into v_total
  from private.collection_summaries cs
  join public.profiles p on p.id = cs.user_id
  where p.show_collection_value = true
    and p.country_code = v_country
    and cs.watch_count > 0;

  if v_show and v_watch_count > 0 then
    select (count(*) + 1)::integer into v_rank
    from private.collection_summaries cs
    join public.profiles p on p.id = cs.user_id
    where p.show_collection_value = true
      and p.country_code = v_country
      and cs.watch_count > 0
      and (
        cs.collection_value_cents > v_value_cents
        or (cs.collection_value_cents = v_value_cents and cs.user_id < v_uid)
      );
  end if;

  return jsonb_build_object(
    'rank', v_rank,
    'total_ranked', v_total,
    'collection_value_cents', v_value_cents,
    'watch_count', v_watch_count,
    'is_public', coalesce(v_show, false),
    'country_code', v_country
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Feed read RPC (keyset-paginated, enforces 3-post locked preview server-side)
-- ---------------------------------------------------------------------------

create or replace function public.get_feed(
  p_section text default 'for_you',
  p_limit integer default 20,
  p_cursor_created_at timestamptz default null,
  p_cursor_id uuid default null
)
returns table (
  id uuid,
  author_id uuid,
  author_display_name text,
  author_handle text,
  author_avatar_url text,
  watch_id uuid,
  wishlist_item_id uuid,
  watch_name text,
  artwork_style text,
  image_url text,
  photo_path text,
  rating smallint,
  rating_tenths smallint,
  description text,
  like_count integer,
  comment_count integer,
  liked_by_me boolean,
  created_at timestamptz,
  updated_at timestamptz,
  is_feed_unlocked boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_unlocked boolean;
  v_section text := lower(coalesce(p_section, 'for_you'));
  v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  if v_section not in ('for_you', 'following') then
    raise exception 'invalid_section' using errcode = 'P0001';
  end if;

  v_unlocked := public.feed_is_unlocked(v_uid);

  if not v_unlocked then
    -- Locked feed: preview the 3 newest non-blocked collector posts plus caller's own wear posts.
    return query
    with preview as (
      select fp.*
      from public.feed_posts fp
      where fp.author_id <> v_uid
        and not exists (
          select 1 from public.user_blocks b
          where (b.blocker_id = v_uid and b.blocked_id = fp.author_id)
             or (b.blocker_id = fp.author_id and b.blocked_id = v_uid)
        )
      order by fp.created_at desc, fp.id desc
      limit 3
    ),
    combined as (
      select * from preview
      union all
      select fp.* from public.feed_posts fp where fp.author_id = v_uid
    )
    select
      c.id,
      c.author_id,
      coalesce(p.display_name, 'Collector') as author_display_name,
      p.handle as author_handle,
      p.avatar_url as author_avatar_url,
      c.watch_id,
      c.wishlist_item_id,
      c.watch_name,
      c.artwork_style,
      c.image_url,
      c.photo_path,
      c.rating,
      c.rating_tenths,
      c.description,
      c.like_count,
      c.comment_count,
      exists (
        select 1 from public.feed_post_likes l
        where l.post_id = c.id and l.user_id = v_uid
      ) as liked_by_me,
      c.created_at,
      c.updated_at,
      false as is_feed_unlocked
    from combined c
    join public.profiles p on p.id = c.author_id
    where (
      v_section = 'for_you'
      or (
        c.author_id <> v_uid
        and exists (
          select 1 from public.follows f
          where f.follower_id = v_uid and f.followee_id = c.author_id
        )
      )
    )
    order by c.created_at desc, c.id desc;
    return;
  end if;

  return query
  select
    fp.id,
    fp.author_id,
    coalesce(p.display_name, 'Collector') as author_display_name,
    p.handle as author_handle,
    p.avatar_url as author_avatar_url,
    fp.watch_id,
    fp.wishlist_item_id,
    fp.watch_name,
    fp.artwork_style,
    fp.image_url,
    fp.photo_path,
    fp.rating,
    fp.rating_tenths,
    fp.description,
    fp.like_count,
    fp.comment_count,
    exists (
      select 1 from public.feed_post_likes l
      where l.post_id = fp.id and l.user_id = v_uid
    ) as liked_by_me,
    fp.created_at,
    fp.updated_at,
    true as is_feed_unlocked
  from public.feed_posts fp
  join public.profiles p on p.id = fp.author_id
  where not exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = v_uid and b.blocked_id = fp.author_id)
       or (b.blocker_id = fp.author_id and b.blocked_id = v_uid)
  )
  and (
    v_section = 'for_you'
    or (
      fp.author_id <> v_uid
      and exists (
        select 1 from public.follows f
        where f.follower_id = v_uid and f.followee_id = fp.author_id
      )
    )
  )
  and (
    p_cursor_created_at is null
    or fp.created_at < p_cursor_created_at
    or (fp.created_at = p_cursor_created_at and fp.id < p_cursor_id)
  )
  order by fp.created_at desc, fp.id desc
  limit v_limit;
end;
$$;

-- ---------------------------------------------------------------------------
-- Wishlist atomic operations
-- ---------------------------------------------------------------------------

create or replace function public.reorder_wishlist(p_item_ids uuid[])
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_expected integer;
  v_matched integer;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select count(*)::integer into v_expected
  from public.wishlist_items
  where user_id = v_uid;

  select count(*)::integer into v_matched
  from public.wishlist_items
  where user_id = v_uid
    and id = any(p_item_ids);

  if v_expected <> coalesce(array_length(p_item_ids, 1), 0) or v_matched <> v_expected then
    raise exception 'wishlist_item_not_found' using errcode = 'P0002';
  end if;

  update public.wishlist_items wi
  set rank = ord.pos - 1
  from unnest(p_item_ids) with ordinality as ord(item_id, pos)
  where wi.id = ord.item_id
    and wi.user_id = v_uid;
end;
$$;

create or replace function public.move_wishlist_to_collection(
  p_wishlist_item_id uuid,
  p_cost numeric default null,
  p_has_box boolean default null,
  p_has_papers boolean default null,
  p_month_bought date default current_date,
  p_personal_notes text default null
)
returns public.watches
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_item public.wishlist_items;
  v_catalog public.watch_catalog;
  v_watch public.watches;
  v_estimated numeric(12, 2);
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select * into v_item
  from public.wishlist_items
  where id = p_wishlist_item_id and user_id = v_uid;

  if v_item.id is null then
    raise exception 'wishlist_item_not_found' using errcode = 'P0002';
  end if;

  if v_item.catalog_id is not null then
    select * into v_catalog from public.watch_catalog where id = v_item.catalog_id;
  end if;

  if v_catalog.id is null and v_item.reference is not null then
    select * into v_catalog
    from public.watch_catalog
    where lower(reference) = lower(v_item.reference)
    limit 1;
  end if;

  -- Inserting into public.watches triggers the Free 3-watch cap check.
  -- If it fails, the whole transaction rolls back and the wishlist item stays put.
  insert into public.watches (
    user_id,
    brand,
    model,
    reference,
    cost,
    currency_code,
    month_bought,
    has_box,
    has_papers,
    personal_notes,
    artwork_style,
    catalog_id,
    identification_status,
    identification_confidence
  )
  values (
    v_uid,
    coalesce(v_item.brand, v_catalog.brand, 'Unknown'),
    coalesce(v_item.model, v_catalog.model, 'Watch'),
    coalesce(v_item.reference, v_catalog.reference),
    coalesce(p_cost, v_item.estimated_price),
    coalesce(v_item.currency_code, 'USD'),
    coalesce(p_month_bought, current_date),
    p_has_box,
    p_has_papers,
    coalesce(p_personal_notes, v_item.notes),
    case
      when v_item.artwork_style <> 'generic' then v_item.artwork_style
      else coalesce(v_catalog.artwork_style, 'generic')
    end,
    v_catalog.id,
    case when v_catalog.id is not null then 'identified' else 'manual' end,
    case when v_catalog.id is not null then 0.920 else null end
  )
  returning * into v_watch;

  -- Seed historical series from catalog when matched, otherwise current estimate.
  if v_catalog.id is not null and exists (
    select 1 from public.catalog_price_history where catalog_id = v_catalog.id
  ) then
    insert into public.watch_valuations (watch_id, valued_at, estimated_value, currency, source, is_sample)
    select v_watch.id, cph.valued_at::timestamptz, cph.estimated_value, cph.currency, cph.source, cph.is_sample
    from public.catalog_price_history cph
    where cph.catalog_id = v_catalog.id;
  else
    v_estimated := coalesce(v_catalog.estimated_market_value, v_item.estimated_price, p_cost, 0);
    insert into public.watch_valuations (watch_id, valued_at, estimated_value, currency, source, is_sample)
    values (v_watch.id, now(), v_estimated, coalesce(v_item.currency_code, 'USD'), 'sample', true);
  end if;

  delete from public.wishlist_items
  where id = v_item.id and user_id = v_uid;

  with reindexed as (
    select id, (row_number() over (order by rank asc, created_at asc) - 1)::integer as new_rank
    from public.wishlist_items
    where user_id = v_uid
  )
  update public.wishlist_items wi
  set rank = reindexed.new_rank
  from reindexed
  where wi.id = reindexed.id;

  return v_watch;
end;
$$;

-- ---------------------------------------------------------------------------
-- Wear logs & idempotent wear-to-feed publishing
-- ---------------------------------------------------------------------------

create or replace function public.log_wear(
  p_watch_id uuid,
  p_worn_on date default current_date,
  p_note text default null,
  p_photo_path text default null
)
returns public.wear_logs
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_entry public.wear_logs;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  insert into public.wear_logs (user_id, watch_id, worn_on, note, photo_path)
  values (v_uid, p_watch_id, coalesce(p_worn_on, current_date), v_note, p_photo_path)
  on conflict (user_id, watch_id, worn_on) do update
    set note = excluded.note,
        photo_path = coalesce(excluded.photo_path, public.wear_logs.photo_path),
        updated_at = now()
  returning * into v_entry;

  return v_entry;
end;
$$;

create or replace function public.post_wear_to_feed(p_wear_log_id uuid)
returns public.feed_posts
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_wear public.wear_logs;
  v_watch public.watches;
  v_post public.feed_posts;
  v_caption text;
  v_watch_name text;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select * into v_wear
  from public.wear_logs
  where id = p_wear_log_id and user_id = v_uid;

  if v_wear.id is null then
    raise exception 'wear_log_not_found' using errcode = 'P0002';
  end if;

  select * into v_watch
  from public.watches
  where id = v_wear.watch_id and user_id = v_uid;

  if v_watch.id is null then
    raise exception 'watch_not_found' using errcode = 'P0002';
  end if;

  v_caption := coalesce(nullif(btrim(coalesce(v_wear.note, '')), ''), 'On the wrist today.');
  v_watch_name := nullif(btrim(concat_ws(' ', v_watch.brand, v_watch.model)), '');
  v_watch_name := coalesce(v_watch_name, 'Wrist shot');

  if v_wear.feed_post_id is not null then
    update public.feed_posts
    set description = v_caption,
        photo_path = v_wear.photo_path,
        watch_name = v_watch_name,
        artwork_style = v_watch.artwork_style,
        updated_at = now()
    where id = v_wear.feed_post_id
      and author_id = v_uid
    returning * into v_post;

    if v_post.id is not null then
      return v_post;
    end if;
  end if;

  perform set_config('app.allow_locked_wear_post', 'on', true);

  insert into public.feed_posts (
    author_id,
    watch_id,
    watch_name,
    artwork_style,
    photo_path,
    description
  )
  values (
    v_uid,
    v_watch.id,
    v_watch_name,
    v_watch.artwork_style,
    v_wear.photo_path,
    v_caption
  )
  returning * into v_post;

  update public.wear_logs
  set feed_post_id = v_post.id
  where id = v_wear.id;

  return v_post;
end;
$$;

-- ---------------------------------------------------------------------------
-- 1:1 Collector Messaging RPCs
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

  if exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = v_uid and b.blocked_id = p_other_user_id)
       or (b.blocker_id = p_other_user_id and b.blocked_id = v_uid)
  ) then
    raise exception 'user_blocked' using errcode = '42501';
  end if;

  v_low := least(v_uid, p_other_user_id);
  v_high := greatest(v_uid, p_other_user_id);

  insert into public.message_threads (participant_low_id, participant_high_id, watch_context)
  values (v_low, v_high, p_watch_context)
  on conflict (participant_low_id, participant_high_id) do update
    set updated_at = now()
  returning * into v_thread;

  return v_thread;
end;
$$;

create or replace function public.send_direct_message(p_thread_id uuid, p_body text)
returns public.direct_messages
language plpgsql
security invoker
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
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_existing text;
  v_reactions jsonb;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select emoji into v_existing
  from public.message_reactions
  where message_id = p_message_id and user_id = v_uid;

  if v_existing = p_emoji then
    delete from public.message_reactions
    where message_id = p_message_id and user_id = v_uid;
  else
    insert into public.message_reactions (message_id, user_id, emoji)
    values (p_message_id, v_uid, p_emoji)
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
security invoker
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
    and (p_cursor_at is null or t.last_message_at < p_cursor_at)
  order by t.last_message_at desc
  limit v_limit;
end;
$$;

-- ---------------------------------------------------------------------------
-- Notifications, Entitlements summary, and Catalog search
-- ---------------------------------------------------------------------------

create or replace function public.mark_notifications_read(p_up_to timestamptz default now())
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_updated integer;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  update public.notifications
  set is_read = true
  where recipient_id = v_uid
    and is_read = false
    and created_at <= coalesce(p_up_to, now());

  get diagnostics v_updated = row_count;
  return v_updated;
end;
$$;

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

  select count(*)::integer into v_ai_used
  from public.ai_calls
  where user_id = v_uid
    and status in ('pending', 'ok', 'error', 'timeout')
    and created_at >= now() - interval '24 hours';

  v_ai_limit := case when v_paid then 50 else 5 end;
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

create or replace function public.search_watch_catalog(
  p_query text default '',
  p_brand text default null,
  p_limit integer default 30
)
returns setof public.watch_catalog
language sql
stable
security invoker
set search_path = 'public', 'extensions'
as $$
  select wc.*
  from public.watch_catalog wc
  where (p_brand is null or btrim(p_brand) = '' or lower(wc.brand) = lower(btrim(p_brand)))
    and (
      p_query is null
      or btrim(p_query) = ''
      or (wc.brand || ' ' || wc.model || ' ' || wc.reference) ilike '%' || btrim(p_query) || '%'
      or similarity(wc.brand || ' ' || wc.model || ' ' || wc.reference, btrim(p_query)) > 0.2
    )
  order by
    case
      when p_query is null or btrim(p_query) = '' then 0
      when lower(wc.reference) = lower(btrim(p_query)) then 0
      else 1
    end asc,
    wc.is_iconic desc,
    wc.brand asc,
    wc.model asc
  limit least(greatest(coalesce(p_limit, 30), 1), 100);
$$;

-- ---------------------------------------------------------------------------
-- Explicit RPC EXECUTE grants (never grant to anon)
-- ---------------------------------------------------------------------------

revoke all on function public.check_handle_available(text) from public, anon;
revoke all on function public.redeem_invite_code(text) from public, anon;
revoke all on function public.get_collector_profile(uuid) from public, anon;
revoke all on function public.get_leaderboard(text, integer, bigint, uuid) from public, anon;
revoke all on function public.get_my_rank(text) from public, anon;
revoke all on function public.get_feed(text, integer, timestamptz, uuid) from public, anon;
revoke all on function public.reorder_wishlist(uuid[]) from public, anon;
revoke all on function public.move_wishlist_to_collection(uuid, numeric, boolean, boolean, date, text) from public, anon;
revoke all on function public.log_wear(uuid, date, text, text) from public, anon;
revoke all on function public.post_wear_to_feed(uuid) from public, anon;
revoke all on function public.open_or_create_thread(uuid, jsonb) from public, anon;
revoke all on function public.send_direct_message(uuid, text) from public, anon;
revoke all on function public.mark_thread_read(uuid) from public, anon;
revoke all on function public.toggle_message_reaction(uuid, text) from public, anon;
revoke all on function public.get_inbox_threads(integer, timestamptz) from public, anon;
revoke all on function public.mark_notifications_read(timestamptz) from public, anon;
revoke all on function public.get_my_entitlement_summary() from public, anon;
revoke all on function public.search_watch_catalog(text, text, integer) from public, anon;

grant execute on function public.check_handle_available(text) to authenticated;
grant execute on function public.redeem_invite_code(text) to authenticated;
grant execute on function public.get_collector_profile(uuid) to authenticated;
grant execute on function public.get_leaderboard(text, integer, bigint, uuid) to authenticated;
grant execute on function public.get_my_rank(text) to authenticated;
grant execute on function public.get_feed(text, integer, timestamptz, uuid) to authenticated;
grant execute on function public.reorder_wishlist(uuid[]) to authenticated;
grant execute on function public.move_wishlist_to_collection(uuid, numeric, boolean, boolean, date, text) to authenticated;
grant execute on function public.log_wear(uuid, date, text, text) to authenticated;
grant execute on function public.post_wear_to_feed(uuid) to authenticated;
grant execute on function public.open_or_create_thread(uuid, jsonb) to authenticated;
grant execute on function public.send_direct_message(uuid, text) to authenticated;
grant execute on function public.mark_thread_read(uuid) to authenticated;
grant execute on function public.toggle_message_reaction(uuid, text) to authenticated;
grant execute on function public.get_inbox_threads(integer, timestamptz) to authenticated;
grant execute on function public.mark_notifications_read(timestamptz) to authenticated;
grant execute on function public.get_my_entitlement_summary() to authenticated;
grant execute on function public.search_watch_catalog(text, text, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Service-role-only atomic RPCs (AI quota reservation & Superwall webhooks)
-- ---------------------------------------------------------------------------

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
  v_paid boolean;
  v_limit integer;
  v_used integer;
  v_call_id uuid;
begin
  perform pg_advisory_xact_lock(hashtext('ai_quota:' || p_user_id::text));

  v_paid := private.has_paid_entitlement(p_user_id);
  v_limit := case when v_paid then 50 else 5 end;

  select count(*)::integer into v_used
  from public.ai_calls
  where user_id = p_user_id
    and status in ('pending', 'ok', 'error', 'timeout')
    and created_at >= now() - interval '24 hours';

  if v_used >= v_limit then
    insert into public.ai_calls (user_id, provider, model, status, latency_ms, cost_cents, error_code)
    values (p_user_id, 'quota', 'none', 'quota_exceeded', 0, 0, 'rate_limited');

    return jsonb_build_object(
      'allowed', false,
      'limit_24h', v_limit,
      'remaining_24h', 0
    );
  end if;

  insert into public.ai_calls (user_id, provider, model, status, latency_ms, cost_cents)
  values (p_user_id, p_provider, p_model, 'pending', 0, 0)
  returning id into v_call_id;

  return jsonb_build_object(
    'allowed', true,
    'call_id', v_call_id,
    'limit_24h', v_limit,
    'remaining_24h', greatest(0, v_limit - v_used - 1)
  );
end;
$$;

create or replace function public.apply_superwall_webhook_event(
  p_event_id text,
  p_event_type text,
  p_event_at timestamptz,
  p_user_id uuid,
  p_payload jsonb,
  p_tier text,
  p_plan text,
  p_offer text,
  p_status text,
  p_product_id text,
  p_expires_at timestamptz,
  p_trial_ends_at timestamptz,
  p_original_transaction_id text,
  p_environment text,
  p_analytics_event_name text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_existing_event_at timestamptz;
begin
  if not exists (select 1 from public.profiles where id = p_user_id) then
    return jsonb_build_object('status', 'user_not_found');
  end if;

  perform pg_advisory_xact_lock(hashtext('entitlement:' || p_user_id::text));

  begin
    insert into public.webhook_events (event_id, provider, event_type, user_id, payload)
    values (p_event_id, 'superwall', p_event_type, p_user_id, coalesce(p_payload, '{}'::jsonb));
  exception
    when unique_violation then
      return jsonb_build_object('status', 'duplicate', 'event_id', p_event_id);
  end;

  select e.last_event_at into v_existing_event_at
  from public.entitlements e
  where e.user_id = p_user_id;

  if v_existing_event_at is not null and p_event_at < v_existing_event_at then
    return jsonb_build_object('status', 'stale_ignored', 'event_id', p_event_id);
  end if;

  insert into public.entitlements (
    user_id, tier, plan, offer, status, product_id,
    expires_at, trial_ends_at, original_transaction_id,
    environment, source, last_event_at, updated_at
  )
  values (
    p_user_id, p_tier, p_plan, p_offer, p_status, p_product_id,
    p_expires_at, p_trial_ends_at, p_original_transaction_id,
    p_environment, 'superwall', p_event_at, now()
  )
  on conflict (user_id) do update
    set tier = excluded.tier,
        plan = excluded.plan,
        offer = excluded.offer,
        status = excluded.status,
        product_id = excluded.product_id,
        expires_at = excluded.expires_at,
        trial_ends_at = excluded.trial_ends_at,
        original_transaction_id = excluded.original_transaction_id,
        environment = excluded.environment,
        source = excluded.source,
        last_event_at = excluded.last_event_at,
        updated_at = now();

  insert into public.events (user_id, name, properties)
  values (
    p_user_id,
    p_analytics_event_name,
    jsonb_build_object(
      'plan', p_plan,
      'offer', p_offer,
      'product_id', p_product_id,
      'environment', p_environment
    )
  );

  return jsonb_build_object(
    'status', 'processed',
    'event_id', p_event_id,
    'entitlement', jsonb_build_object(
      'tier', p_tier,
      'plan', p_plan,
      'offer', p_offer,
      'status', p_status
    )
  );
end;
$$;

revoke all on function public.reserve_ai_scan_slot(uuid, text, text) from public, anon, authenticated;
grant execute on function public.reserve_ai_scan_slot(uuid, text, text) to service_role;

revoke all on function public.apply_superwall_webhook_event(text, text, timestamptz, uuid, jsonb, text, text, text, text, text, timestamptz, timestamptz, text, text, text) from public, anon, authenticated;
grant execute on function public.apply_superwall_webhook_event(text, text, timestamptz, uuid, jsonb, text, text, text, text, text, timestamptz, timestamptz, text, text, text) to service_role;
