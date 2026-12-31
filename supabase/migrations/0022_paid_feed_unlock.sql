-- Paid Monthly, Annual, and Lifetime collectors can use the Feed without three invites.
-- A lapsed plan locks the Feed again unless three friends already joined.
-- The paid check reads entitlements directly so RLS policies, which run as the
-- caller, do not need EXECUTE on private.has_paid_entitlement.

create or replace function public.feed_is_unlocked(uid uuid)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (
      select p.feed_unlocked_at is not null
        or public.accepted_invite_count(p.id) >= 3
        or exists (
          select 1
          from public.entitlements e
          where e.user_id = p.id
            and e.tier in ('standard', 'premium')
            and (
              (e.status in ('active', 'trialing') and (e.expires_at is null or e.expires_at > now()))
              or (e.status = 'canceled' and e.expires_at is not null and e.expires_at > now())
            )
        )
      from public.profiles p
      where p.id = uid
    ),
    false
  );
$$;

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
    'is_paid', private.has_paid_entitlement(p_target_user_id),
    'wearing_today', v_wearing_today,
    'watches', v_watches,
    'wishlist', v_wishlist
  );
end;
$$;
