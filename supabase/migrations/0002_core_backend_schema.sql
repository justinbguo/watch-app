-- TimeBox core backend schema, privacy hardening, social graph, messaging,
-- catalog/price history, wear logs, notifications, AI metering, and webhooks.

create extension if not exists pg_trgm;

-- ---------------------------------------------------------------------------
-- Hardened helper functions
-- ---------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.is_blocked(other_id uuid)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_blocks b
    where (
      b.blocker_id = (select auth.uid())
      and b.blocked_id = other_id
    ) or (
      b.blocker_id = other_id
      and b.blocked_id = (select auth.uid())
    )
  );
$$;

create or replace function public.accepted_invite_count(inviter uuid)
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  select count(*)::integer
  from public.invites i
  where i.inviter_id = inviter
    and i.status = 'accepted'
    and i.invitee_id is not null;
$$;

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
      from public.profiles p
      where p.id = uid
    ),
    false
  );
$$;

-- ---------------------------------------------------------------------------
-- Reference watch catalog & price history (swappable licensed data boundary)
-- ---------------------------------------------------------------------------

create table public.watch_catalog (
  id text primary key,
  brand text not null,
  model text not null,
  line_name text not null,
  reference text not null,
  movement text,
  case_size text,
  artwork_style text not null default 'generic',
  estimated_market_value numeric(12, 2) not null check (estimated_market_value >= 0),
  currency text not null default 'USD',
  source text not null default 'sample',
  is_iconic boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index watch_catalog_brand_model_idx on public.watch_catalog (brand, model);
create index watch_catalog_reference_lower_idx on public.watch_catalog (lower(reference));
create index watch_catalog_search_trgm_idx
  on public.watch_catalog
  using gin ((brand || ' ' || model || ' ' || reference) gin_trgm_ops);

create trigger watch_catalog_set_updated_at
before update on public.watch_catalog
for each row execute function public.set_updated_at();

create table public.catalog_price_history (
  id uuid primary key default gen_random_uuid(),
  catalog_id text not null references public.watch_catalog (id) on delete cascade,
  valued_at date not null,
  estimated_value numeric(12, 2) not null check (estimated_value >= 0),
  currency text not null default 'USD',
  source text not null default 'sample',
  is_sample boolean not null default true,
  created_at timestamptz not null default now(),
  constraint catalog_price_history_unique_point unique (catalog_id, valued_at, source)
);

create index catalog_price_history_catalog_valued_idx
  on public.catalog_price_history (catalog_id, valued_at desc);

-- ---------------------------------------------------------------------------
-- profiles updates + anti-tamper guard
-- ---------------------------------------------------------------------------

alter table public.profiles
  add column handle text,
  add column country_code text not null default 'US'
    check (country_code ~ '^[A-Z]{2}$');

update public.profiles
set handle = '@collector_' || substr(replace(id::text, '-', ''), 1, 8)
where handle is null;

alter table public.profiles
  alter column handle set not null,
  alter column show_collection_value set default true,
  add constraint profiles_handle_format_chk check (handle ~ '^@[a-z0-9._]{2,30}$');

create unique index profiles_handle_lower_uidx on public.profiles (lower(handle));
create index profiles_country_public_idx
  on public.profiles (country_code, id)
  where show_collection_value = true;

create or replace function private.is_client_role()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce(current_setting('role', true), '') in ('authenticated', 'anon')
      or coalesce(current_setting('request.jwt.claim.role', true), '') in ('authenticated', 'anon');
$$;

revoke all on function private.is_client_role() from public, anon, authenticated;

create or replace function private.guard_profile_updates()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  bypass text := current_setting('app.allow_protected_profile_update', true);
begin
  if private.is_client_role() and coalesce(bypass, '') <> 'on' then
    if new.feed_unlocked_at is distinct from old.feed_unlocked_at then
      raise exception 'feed_unlocked_at is managed by the server' using errcode = '42501';
    end if;
    if new.invite_code is distinct from old.invite_code then
      raise exception 'invite_code cannot be modified' using errcode = '42501';
    end if;
  end if;
  if new.handle is not null then
    new.handle := lower(btrim(new.handle));
    if left(new.handle, 1) <> '@' then
      new.handle := '@' || new.handle;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.guard_profile_updates() from public, anon, authenticated;

create trigger profiles_guard_protected_columns
before update on public.profiles
for each row execute function private.guard_profile_updates();

-- ---------------------------------------------------------------------------
-- user_settings (strictly owner-only private preferences & onboarding state)
-- ---------------------------------------------------------------------------

create table public.user_settings (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  haptics_enabled boolean not null default true,
  currency_code text not null default 'USD',
  appearance text not null default 'system'
    check (appearance in ('system', 'light', 'dark')),
  daily_wear_reminder_enabled boolean not null default false,
  custom_note_tags text[] not null default '{}',
  onboarding_completed boolean not null default false,
  onboarding_step text not null default 'hook',
  onboarding_answers jsonb not null default '{}'::jsonb,
  notification_prompt_shown boolean not null default false,
  setup_dismissed boolean not null default false,
  tour_pending boolean not null default false,
  birthday date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger user_settings_set_updated_at
before update on public.user_settings
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- private.collection_summaries (maintained totals for O(log N) leaderboard)
-- ---------------------------------------------------------------------------

create table private.collection_summaries (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  watch_count integer not null default 0 check (watch_count >= 0),
  collection_value_cents bigint not null default 0 check (collection_value_cents >= 0),
  updated_at timestamptz not null default now()
);

create index collection_summaries_rank_idx
  on private.collection_summaries (collection_value_cents desc, user_id asc)
  where watch_count > 0;

create or replace function private.recompute_collection_summary(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_watch_count integer;
  v_total_cents bigint;
begin
  if p_user_id is null then
    return;
  end if;

  -- Skip cleanly if the profile itself is being cascade-deleted.
  if not exists (select 1 from public.profiles where id = p_user_id) then
    return;
  end if;

  -- Serialize concurrent watch/valuation writes for the same owner.
  perform pg_advisory_xact_lock(hashtext('summary:' || p_user_id::text));

  select
    count(*)::integer,
    coalesce(sum(round(coalesce(lv.estimated_value, 0) * 100)::bigint), 0)
  into v_watch_count, v_total_cents
  from public.watches w
  left join lateral (
    select v.estimated_value
    from public.watch_valuations v
    where v.watch_id = w.id
    order by v.valued_at desc, v.created_at desc
    limit 1
  ) lv on true
  where w.user_id = p_user_id;

  insert into private.collection_summaries (user_id, watch_count, collection_value_cents, updated_at)
  values (p_user_id, coalesce(v_watch_count, 0), coalesce(v_total_cents, 0), now())
  on conflict (user_id) do update
    set watch_count = excluded.watch_count,
        collection_value_cents = excluded.collection_value_cents,
        updated_at = now();
end;
$$;

revoke all on function private.recompute_collection_summary(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- entitlements enhancements (keep tier/status/product_id/expires_at/source)
-- ---------------------------------------------------------------------------

alter table public.entitlements
  add column plan text not null default 'free'
    check (plan in ('free', 'standard_monthly', 'standard_annual', 'premium_annual')),
  add column offer text not null default 'list_price'
    check (offer in ('list_price', 'rescue')),
  add column trial_ends_at timestamptz,
  add column original_transaction_id text,
  add column environment text not null default 'production'
    check (environment in ('sandbox', 'production')),
  add column last_event_at timestamptz;

create index entitlements_original_tx_idx
  on public.entitlements (original_transaction_id)
  where original_transaction_id is not null;

-- ---------------------------------------------------------------------------
-- watches updates + Free 3-watch cap enforcement + owner-only privacy
-- ---------------------------------------------------------------------------

alter table public.watches
  add column currency_code text not null default 'USD',
  add column artwork_style text not null default 'generic',
  add column catalog_id text references public.watch_catalog (id) on delete set null;

create index watches_catalog_id_idx on public.watches (catalog_id) where catalog_id is not null;

create or replace function private.has_paid_entitlement(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.entitlements e
    where e.user_id = p_user_id
      and e.tier in ('standard', 'premium')
      and (
        (e.status in ('active', 'trialing') and (e.expires_at is null or e.expires_at > now()))
        or (e.status = 'canceled' and e.expires_at is not null and e.expires_at > now())
      )
  );
$$;

revoke all on function private.has_paid_entitlement(uuid) from public, anon, authenticated;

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

  if v_owned >= 3 then
    raise exception 'watch_limit_reached'
      using errcode = 'P0001',
            detail = 'Free tier is capped at 3 owned watches.';
  end if;

  return new;
end;
$$;

revoke all on function private.enforce_watch_limit() from public, anon, authenticated;

create trigger watches_enforce_entitlement_cap
before insert on public.watches
for each row execute function private.enforce_watch_limit();

create or replace function private.trg_watches_summary()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    perform private.recompute_collection_summary(old.user_id);
  else
    perform private.recompute_collection_summary(new.user_id);
  end if;
  return null;
end;
$$;

revoke all on function private.trg_watches_summary() from public, anon, authenticated;

create trigger watches_recompute_summary
after insert or update or delete on public.watches
for each row execute function private.trg_watches_summary();

create or replace function private.trg_valuations_summary()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_watch_id uuid := case when tg_op = 'DELETE' then old.watch_id else new.watch_id end;
begin
  select w.user_id into v_owner
  from public.watches w
  where w.id = v_watch_id;

  if v_owner is not null then
    perform private.recompute_collection_summary(v_owner);
  end if;
  return null;
end;
$$;

revoke all on function private.trg_valuations_summary() from public, anon, authenticated;

create trigger watch_valuations_recompute_summary
after insert or update or delete on public.watch_valuations
for each row execute function private.trg_valuations_summary();

-- ---------------------------------------------------------------------------
-- wishlist_items updates
-- ---------------------------------------------------------------------------

alter table public.wishlist_items
  add column currency_code text not null default 'USD',
  add column rank integer not null default 0 check (rank >= 0),
  add column artwork_style text not null default 'generic',
  add column catalog_id text references public.watch_catalog (id) on delete set null;

create index wishlist_items_user_rank_idx
  on public.wishlist_items (user_id, rank asc, created_at asc);

-- ---------------------------------------------------------------------------
-- feed_posts updates + wear_logs
-- ---------------------------------------------------------------------------

alter table public.feed_posts
  add column watch_name text,
  add column artwork_style text,
  add column photo_path text,
  add column rating_tenths smallint
    check (rating_tenths is null or (rating_tenths >= 0 and rating_tenths <= 100)),
  add column like_count integer not null default 0 check (like_count >= 0),
  add column comment_count integer not null default 0 check (comment_count >= 0);

create index feed_posts_cursor_idx on public.feed_posts (created_at desc, id desc);
create index feed_posts_author_created_idx on public.feed_posts (author_id, created_at desc, id desc);

create table public.wear_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  watch_id uuid not null references public.watches (id) on delete cascade,
  worn_on date not null,
  note text check (note is null or char_length(note) <= 500),
  photo_path text,
  feed_post_id uuid references public.feed_posts (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint wear_logs_one_per_watch_per_day unique (user_id, watch_id, worn_on)
);

create index wear_logs_user_worn_on_idx on public.wear_logs (user_id, worn_on desc, created_at desc);
create index wear_logs_watch_worn_on_idx on public.wear_logs (watch_id, worn_on desc);
create index wear_logs_feed_post_id_idx on public.wear_logs (feed_post_id) where feed_post_id is not null;

create trigger wear_logs_set_updated_at
before update on public.wear_logs
for each row execute function public.set_updated_at();

create or replace function private.validate_wear_log_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.watches w
    where w.id = new.watch_id and w.user_id = new.user_id
  ) then
    raise exception 'watch_not_owned' using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function private.validate_wear_log_owner() from public, anon, authenticated;

create trigger wear_logs_validate_owner
before insert or update on public.wear_logs
for each row execute function private.validate_wear_log_owner();

create or replace function private.feed_posts_before_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  bypass text := current_setting('app.allow_counter_update', true);
begin
  -- Keep smallint rating (1..10) and rating_tenths (0..100) aligned.
  if new.rating_tenths is not null then
    if new.rating_tenths = 0 then
      new.rating := null;
    else
      new.rating := least(10, greatest(1, round(new.rating_tenths::numeric / 10.0)::smallint));
    end if;
  elsif new.rating is not null then
    new.rating_tenths := (new.rating * 10)::smallint;
  end if;

  if private.is_client_role() and coalesce(bypass, '') <> 'on' then
    if tg_op = 'INSERT' then
      new.like_count := 0;
      new.comment_count := 0;
      new.created_at := now();
    else
      new.like_count := old.like_count;
      new.comment_count := old.comment_count;
      new.created_at := old.created_at;
    end if;
  end if;

  return new;
end;
$$;

revoke all on function private.feed_posts_before_write() from public, anon, authenticated;

create trigger feed_posts_sync_rating_and_counters
before insert or update on public.feed_posts
for each row execute function private.feed_posts_before_write();

create or replace function private.feed_posts_sync_wear()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.wear_logs wl
  set photo_path = new.photo_path,
      note = case
        when wl.note is not null or new.description is distinct from 'On the wrist today.'
          then new.description
        else wl.note
      end,
      feed_post_id = case when wl.watch_id = new.watch_id then wl.feed_post_id else null end
  where wl.feed_post_id = new.id;
  return null;
end;
$$;

revoke all on function private.feed_posts_sync_wear() from public, anon, authenticated;

create trigger feed_posts_after_update_sync_wear
after update of description, photo_path, watch_id on public.feed_posts
for each row execute function private.feed_posts_sync_wear();

-- ---------------------------------------------------------------------------
-- feed_post_likes, feed_comments, feed_comment_likes
-- ---------------------------------------------------------------------------

create table public.feed_post_likes (
  post_id uuid not null references public.feed_posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create index feed_post_likes_user_idx on public.feed_post_likes (user_id, post_id);

create table public.feed_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.feed_posts (id) on delete cascade,
  parent_id uuid references public.feed_comments (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 500),
  like_count integer not null default 0 check (like_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index feed_comments_post_created_idx
  on public.feed_comments (post_id, created_at asc, id asc);
create index feed_comments_parent_idx
  on public.feed_comments (parent_id)
  where parent_id is not null;
create index feed_comments_author_idx on public.feed_comments (author_id);

create trigger feed_comments_set_updated_at
before update on public.feed_comments
for each row execute function public.set_updated_at();

create table public.feed_comment_likes (
  comment_id uuid not null references public.feed_comments (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

create index feed_comment_likes_user_idx on public.feed_comment_likes (user_id, comment_id);

-- ---------------------------------------------------------------------------
-- follows & notifications
-- ---------------------------------------------------------------------------

create table public.follows (
  follower_id uuid not null references public.profiles (id) on delete cascade,
  followee_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followee_id),
  constraint follows_no_self_chk check (follower_id <> followee_id)
);

create index follows_followee_created_idx on public.follows (followee_id, created_at desc);
create index follows_follower_created_idx on public.follows (follower_id, created_at desc);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  actor_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('like', 'comment', 'reply', 'mention', 'follow')),
  post_id uuid references public.feed_posts (id) on delete cascade,
  comment_id uuid references public.feed_comments (id) on delete cascade,
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  constraint notifications_no_self_chk check (recipient_id <> actor_id)
);

create index notifications_recipient_unread_idx
  on public.notifications (recipient_id, is_read, created_at desc);
create index notifications_recipient_cursor_idx
  on public.notifications (recipient_id, created_at desc, id desc);
create index notifications_actor_idx on public.notifications (actor_id);
create index notifications_post_idx on public.notifications (post_id) where post_id is not null;
create index notifications_comment_idx on public.notifications (comment_id) where comment_id is not null;

create or replace function private.insert_notification(
  p_recipient_id uuid,
  p_actor_id uuid,
  p_kind text,
  p_post_id uuid default null,
  p_comment_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_recipient_id is null or p_actor_id is null or p_recipient_id = p_actor_id then
    return;
  end if;

  if exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = p_recipient_id and b.blocked_id = p_actor_id)
       or (b.blocker_id = p_actor_id and b.blocked_id = p_recipient_id)
  ) then
    return;
  end if;

  insert into public.notifications (recipient_id, actor_id, kind, post_id, comment_id)
  values (p_recipient_id, p_actor_id, p_kind, p_post_id, p_comment_id);
end;
$$;

revoke all on function private.insert_notification(uuid, uuid, text, uuid, uuid) from public, anon, authenticated;

-- Likes -> counter + notification
create or replace function private.trg_feed_post_likes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_author_id uuid;
begin
  perform set_config('app.allow_counter_update', 'on', true);
  if tg_op = 'INSERT' then
    update public.feed_posts
    set like_count = like_count + 1
    where id = new.post_id
    returning author_id into v_author_id;

    perform private.insert_notification(v_author_id, new.user_id, 'like', new.post_id, null);
  elsif tg_op = 'DELETE' then
    update public.feed_posts
    set like_count = greatest(0, like_count - 1)
    where id = old.post_id;
  end if;
  return null;
end;
$$;

revoke all on function private.trg_feed_post_likes() from public, anon, authenticated;

create trigger feed_post_likes_maintain_count
after insert or delete on public.feed_post_likes
for each row execute function private.trg_feed_post_likes();

-- Comments -> 1-level flatten, counter guard, count maintenance, comment/reply/@mention notifications
create or replace function private.trg_feed_comments_before_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_target_post_id uuid;
  v_target_parent_id uuid;
  bypass text := current_setting('app.allow_counter_update', true);
begin
  new.body := btrim(new.body);

  if tg_op = 'INSERT' then
    if new.parent_id is not null then
      select c.post_id, c.parent_id
      into v_target_post_id, v_target_parent_id
      from public.feed_comments c
      where c.id = new.parent_id;

      if v_target_post_id is null or v_target_post_id <> new.post_id then
        raise exception 'comment_not_found' using errcode = 'P0002';
      end if;

      -- Threads stay one level deep: reply-to-reply attaches to the root comment.
      new.parent_id := coalesce(v_target_parent_id, new.parent_id);
    end if;

    if private.is_client_role() and coalesce(bypass, '') <> 'on' then
      new.like_count := 0;
      new.created_at := now();
    end if;
  elsif tg_op = 'UPDATE' then
    if private.is_client_role() and coalesce(bypass, '') <> 'on' then
      new.like_count := old.like_count;
      new.created_at := old.created_at;
    end if;
  end if;

  return new;
end;
$$;

revoke all on function private.trg_feed_comments_before_write() from public, anon, authenticated;

create trigger feed_comments_before_write
before insert or update on public.feed_comments
for each row execute function private.trg_feed_comments_before_write();

create or replace function private.trg_feed_comments_after_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_post_author uuid;
  v_parent_author uuid;
  v_notified uuid[] := array[]::uuid[];
  v_mention record;
begin
  perform set_config('app.allow_counter_update', 'on', true);

  if tg_op = 'INSERT' then
    update public.feed_posts
    set comment_count = comment_count + 1
    where id = new.post_id
    returning author_id into v_post_author;

    if new.parent_id is not null then
      select c.author_id into v_parent_author
      from public.feed_comments c
      where c.id = new.parent_id;

      if v_parent_author is not null and v_parent_author <> new.author_id then
        perform private.insert_notification(v_parent_author, new.author_id, 'reply', new.post_id, new.id);
        v_notified := array_append(v_notified, v_parent_author);
      end if;
    end if;

    if v_post_author is not null
       and v_post_author <> new.author_id
       and not (v_post_author = any(v_notified)) then
      perform private.insert_notification(v_post_author, new.author_id, 'comment', new.post_id, new.id);
      v_notified := array_append(v_notified, v_post_author);
    end if;

    for v_mention in
      select distinct p.id as recipient_id
      from regexp_matches(lower(new.body), '(^|[^a-z0-9._@])(@[a-z0-9._]+)', 'g') m
      join public.profiles p
        on lower(p.handle) = rtrim(m[2], '.')
      where p.id <> new.author_id
    loop
      if not (v_mention.recipient_id = any(v_notified)) then
        perform private.insert_notification(v_mention.recipient_id, new.author_id, 'mention', new.post_id, new.id);
        v_notified := array_append(v_notified, v_mention.recipient_id);
      end if;
    end loop;
  elsif tg_op = 'DELETE' then
    update public.feed_posts
    set comment_count = greatest(0, comment_count - 1)
    where id = old.post_id;
  end if;

  return null;
end;
$$;

revoke all on function private.trg_feed_comments_after_write() from public, anon, authenticated;

create trigger feed_comments_after_write
after insert or delete on public.feed_comments
for each row execute function private.trg_feed_comments_after_write();

create or replace function private.trg_feed_comment_likes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform set_config('app.allow_counter_update', 'on', true);
  if tg_op = 'INSERT' then
    update public.feed_comments
    set like_count = like_count + 1
    where id = new.comment_id;
  elsif tg_op = 'DELETE' then
    update public.feed_comments
    set like_count = greatest(0, like_count - 1)
    where id = old.comment_id;
  end if;
  return null;
end;
$$;

revoke all on function private.trg_feed_comment_likes() from public, anon, authenticated;

create trigger feed_comment_likes_maintain_count
after insert or delete on public.feed_comment_likes
for each row execute function private.trg_feed_comment_likes();

-- Follows -> notification; Block -> removes follows in both directions
create or replace function private.trg_follows_after_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.insert_notification(new.followee_id, new.follower_id, 'follow', null, null);
  return null;
end;
$$;

revoke all on function private.trg_follows_after_insert() from public, anon, authenticated;

create trigger follows_after_insert_notify
after insert on public.follows
for each row execute function private.trg_follows_after_insert();

create or replace function private.trg_user_blocks_clear_follows()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.follows
  where (follower_id = new.blocker_id and followee_id = new.blocked_id)
     or (follower_id = new.blocked_id and followee_id = new.blocker_id);
  return null;
end;
$$;

revoke all on function private.trg_user_blocks_clear_follows() from public, anon, authenticated;

create trigger user_blocks_after_insert_clear_follows
after insert on public.user_blocks
for each row execute function private.trg_user_blocks_clear_follows();

-- ---------------------------------------------------------------------------
-- 1:1 Collector Messaging (Realtime-ready, canonical participant pair)
-- ---------------------------------------------------------------------------

create table public.message_threads (
  id uuid primary key default gen_random_uuid(),
  participant_low_id uuid not null references public.profiles (id) on delete cascade,
  participant_high_id uuid not null references public.profiles (id) on delete cascade,
  watch_context jsonb,
  last_message_preview text not null default '',
  last_message_at timestamptz not null default now(),
  participant_low_unread_count integer not null default 0 check (participant_low_unread_count >= 0),
  participant_high_unread_count integer not null default 0 check (participant_high_unread_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint message_threads_ordered_pair_chk check (participant_low_id < participant_high_id),
  constraint message_threads_unique_pair unique (participant_low_id, participant_high_id)
);

create index message_threads_low_idx on public.message_threads (participant_low_id, last_message_at desc);
create index message_threads_high_idx on public.message_threads (participant_high_id, last_message_at desc);

create trigger message_threads_set_updated_at
before update on public.message_threads
for each row execute function public.set_updated_at();

create table public.direct_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.message_threads (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index direct_messages_thread_cursor_idx
  on public.direct_messages (thread_id, created_at desc, id desc);
create index direct_messages_sender_idx on public.direct_messages (sender_id);

create or replace function private.trg_direct_messages_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.is_client_role() then
    new.created_at := now();
  end if;
  return new;
end;
$$;

revoke all on function private.trg_direct_messages_before_insert() from public, anon, authenticated;

create trigger direct_messages_before_insert_timestamp
before insert on public.direct_messages
for each row execute function private.trg_direct_messages_before_insert();

create table public.message_reactions (
  message_id uuid not null references public.direct_messages (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 16),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id)
);

create index message_reactions_user_idx on public.message_reactions (user_id);

create or replace function private.trg_direct_messages_after_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.message_threads t
  set last_message_preview = left(btrim(new.body), 200),
      last_message_at = new.created_at,
      updated_at = new.created_at,
      participant_low_unread_count = case
        when new.sender_id = t.participant_low_id then 0
        else t.participant_low_unread_count + 1
      end,
      participant_high_unread_count = case
        when new.sender_id = t.participant_high_id then 0
        else t.participant_high_unread_count + 1
      end
  where t.id = new.thread_id;
  return null;
end;
$$;

revoke all on function private.trg_direct_messages_after_insert() from public, anon, authenticated;

create trigger direct_messages_after_insert_update_thread
after insert on public.direct_messages
for each row execute function private.trg_direct_messages_after_insert();

-- ---------------------------------------------------------------------------
-- Server-only operational tables: ai_calls & webhook_events
-- ---------------------------------------------------------------------------

create table public.ai_calls (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles (id) on delete set null,
  provider text not null,
  model text not null,
  fallback_used boolean not null default false,
  status text not null check (status in ('pending', 'ok', 'error', 'timeout', 'quota_exceeded')),
  latency_ms integer not null default 0 check (latency_ms >= 0),
  input_tokens integer not null default 0 check (input_tokens >= 0),
  output_tokens integer not null default 0 check (output_tokens >= 0),
  cost_cents integer not null default 0 check (cost_cents >= 0),
  catalog_match_id text references public.watch_catalog (id) on delete set null,
  confidence numeric(4, 3) check (confidence is null or (confidence >= 0 and confidence <= 1)),
  error_code text,
  created_at timestamptz not null default now()
);

create index ai_calls_user_created_idx on public.ai_calls (user_id, created_at desc);

create table public.webhook_events (
  event_id text primary key,
  provider text not null,
  event_type text not null,
  user_id uuid references public.profiles (id) on delete set null,
  payload jsonb not null default '{}'::jsonb,
  processed_at timestamptz not null default now()
);

create index webhook_events_user_idx on public.webhook_events (user_id, processed_at desc);

-- ---------------------------------------------------------------------------
-- Updated auth signup trigger: creates profile (unique handle), entitlement,
-- user_settings, and private.collection_summaries atomically.
-- ---------------------------------------------------------------------------

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_display_name text;
  v_base_handle text;
  v_handle text;
begin
  v_display_name := nullif(btrim(coalesce(
    new.raw_user_meta_data ->> 'display_name',
    new.raw_user_meta_data ->> 'full_name',
    split_part(coalesce(new.email, ''), '@', 1)
  )), '');

  v_base_handle := regexp_replace(
    lower(coalesce(new.raw_user_meta_data ->> 'handle', v_display_name, 'collector')),
    '[^a-z0-9._]',
    '',
    'g'
  );
  if char_length(v_base_handle) < 2 then
    v_base_handle := 'collector';
  end if;
  v_base_handle := left(v_base_handle, 20);
  v_handle := '@' || v_base_handle;

  if exists (select 1 from public.profiles p where lower(p.handle) = lower(v_handle)) then
    v_handle := '@' || left(v_base_handle, 19) || '_' || substr(replace(new.id::text, '-', ''), 1, 8);
  end if;

  insert into public.profiles (id, display_name, handle, show_collection_value)
  values (new.id, coalesce(v_display_name, 'Collector'), v_handle, true);

  insert into public.entitlements (user_id, tier, plan, offer, status)
  values (new.id, 'free', 'free', 'list_price', 'active');

  insert into public.user_settings (user_id)
  values (new.id);

  insert into private.collection_summaries (user_id, watch_count, collection_value_cents)
  values (new.id, 0, 0);

  return new;
end;
$$;

revoke all on function private.handle_new_user() from public, anon, authenticated;

-- Backfill user_settings & collection_summaries for any pre-existing profiles.
insert into public.user_settings (user_id)
select p.id from public.profiles p
on conflict (user_id) do nothing;

insert into private.collection_summaries (user_id, watch_count, collection_value_cents)
select p.id, 0, 0 from public.profiles p
on conflict (user_id) do nothing;

-- ---------------------------------------------------------------------------
-- Tighten existing RLS policies & enable RLS on all new tables
-- ---------------------------------------------------------------------------

-- Watches: strictly owner-only direct table reads (public showcase goes through RPC)
drop policy if exists watches_select_visible on public.watches;
create policy watches_select_own
on public.watches
for select
to authenticated
using ((select auth.uid()) = user_id);

-- Watch valuations: strictly owner-only direct reads; owners may insert manual/catalog estimates
drop policy if exists watch_valuations_select_visible on public.watch_valuations;
create policy watch_valuations_select_own
on public.watch_valuations
for select
to authenticated
using (
  exists (
    select 1 from public.watches w
    where w.id = watch_valuations.watch_id
      and w.user_id = (select auth.uid())
  )
);

create policy watch_valuations_insert_own
on public.watch_valuations
for insert
to authenticated
with check (
  exists (
    select 1 from public.watches w
    where w.id = watch_valuations.watch_id
      and w.user_id = (select auth.uid())
  )
  and source in ('sample', 'manual', 'catalog')
  and valued_at <= now() + interval '5 minutes'
);

create or replace function private.trg_watch_valuations_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.is_client_role() then
    new.created_at := now();
    if new.valued_at > now() + interval '5 minutes' then
      raise exception 'future_valuation_disallowed' using errcode = '22007';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.trg_watch_valuations_before_insert() from public, anon, authenticated;

create trigger watch_valuations_before_insert_guard
before insert on public.watch_valuations
for each row execute function private.trg_watch_valuations_before_insert();

-- Invites: prevent clients from forging accepted invites directly
drop policy if exists invites_insert_own on public.invites;
drop policy if exists invites_update_involved on public.invites;
revoke insert, update on public.invites from authenticated;

-- Feed posts: direct inserts require unlocked feed; wear-log posts while locked go through post_wear_to_feed RPC
drop policy if exists feed_posts_insert_own_unlocked on public.feed_posts;
create policy feed_posts_insert_own
on public.feed_posts
for insert
to authenticated
with check (
  (select auth.uid()) = author_id
  and public.feed_is_unlocked((select auth.uid()))
);

-- Enable RLS on every new public table
alter table public.watch_catalog enable row level security;
alter table public.catalog_price_history enable row level security;
alter table public.user_settings enable row level security;
alter table public.wear_logs enable row level security;
alter table public.feed_post_likes enable row level security;
alter table public.feed_comments enable row level security;
alter table public.feed_comment_likes enable row level security;
alter table public.follows enable row level security;
alter table public.notifications enable row level security;
alter table public.message_threads enable row level security;
alter table public.direct_messages enable row level security;
alter table public.message_reactions enable row level security;
alter table public.ai_calls enable row level security;
alter table public.webhook_events enable row level security;

-- watch_catalog & catalog_price_history: readable by authenticated users
create policy watch_catalog_select_authenticated
on public.watch_catalog
for select
to authenticated
using ((select auth.uid()) is not null);

create policy catalog_price_history_select_authenticated
on public.catalog_price_history
for select
to authenticated
using ((select auth.uid()) is not null);

-- user_settings: strictly owner-only
create policy user_settings_select_own
on public.user_settings
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy user_settings_insert_own
on public.user_settings
for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy user_settings_update_own
on public.user_settings
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

-- wear_logs: strictly owner-only direct table access
create policy wear_logs_select_own
on public.wear_logs
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy wear_logs_insert_own
on public.wear_logs
for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy wear_logs_update_own
on public.wear_logs
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy wear_logs_delete_own
on public.wear_logs
for delete
to authenticated
using ((select auth.uid()) = user_id);

-- feed_post_likes
create policy feed_post_likes_select_visible
on public.feed_post_likes
for select
to authenticated
using (
  (select auth.uid()) = user_id
  or not public.is_blocked(user_id)
);

create policy feed_post_likes_insert_own
on public.feed_post_likes
for insert
to authenticated
with check (
  (select auth.uid()) = user_id
  and exists (
    select 1 from public.feed_posts fp
    where fp.id = feed_post_likes.post_id
      and (
        fp.author_id = (select auth.uid())
        or not public.is_blocked(fp.author_id)
      )
  )
);

create policy feed_post_likes_delete_own
on public.feed_post_likes
for delete
to authenticated
using ((select auth.uid()) = user_id);

-- feed_comments (helper avoids self-referencing RLS recursion on parent_id)
create or replace function public.comment_parent_is_visible(p_parent_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_parent_id is null
    or exists (
      select 1
      from public.feed_comments parent
      where parent.id = p_parent_id
        and not exists (
          select 1 from public.user_blocks b
          where (b.blocker_id = (select auth.uid()) and b.blocked_id = parent.author_id)
             or (b.blocker_id = parent.author_id and b.blocked_id = (select auth.uid()))
        )
    );
$$;

revoke all on function public.comment_parent_is_visible(uuid) from public, anon;
grant execute on function public.comment_parent_is_visible(uuid) to authenticated;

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
            public.feed_is_unlocked((select auth.uid()))
            and not public.is_blocked(fp.author_id)
          )
        )
    )
  )
);

create policy feed_comments_insert_own
on public.feed_comments
for insert
to authenticated
with check (
  (select auth.uid()) = author_id
  and exists (
    select 1 from public.feed_posts fp
    where fp.id = feed_comments.post_id
      and (
        fp.author_id = (select auth.uid())
        or (
          public.feed_is_unlocked((select auth.uid()))
          and not public.is_blocked(fp.author_id)
        )
      )
  )
);

create policy feed_comments_delete_own
on public.feed_comments
for delete
to authenticated
using ((select auth.uid()) = author_id);

-- feed_comment_likes
create policy feed_comment_likes_select_visible
on public.feed_comment_likes
for select
to authenticated
using ((select auth.uid()) = user_id or not public.is_blocked(user_id));

create policy feed_comment_likes_insert_own
on public.feed_comment_likes
for insert
to authenticated
with check (
  (select auth.uid()) = user_id
  and exists (
    select 1 from public.feed_comments c
    where c.id = feed_comment_likes.comment_id
      and not public.is_blocked(c.author_id)
  )
);

create policy feed_comment_likes_delete_own
on public.feed_comment_likes
for delete
to authenticated
using ((select auth.uid()) = user_id);

-- follows
create policy follows_select_visible
on public.follows
for select
to authenticated
using (
  not public.is_blocked(follower_id)
  and not public.is_blocked(followee_id)
);

create policy follows_insert_own
on public.follows
for insert
to authenticated
with check (
  (select auth.uid()) = follower_id
  and not public.is_blocked(followee_id)
);

create policy follows_delete_own
on public.follows
for delete
to authenticated
using ((select auth.uid()) = follower_id);

-- notifications (read & mark read only; inserts come solely from triggers/service_role)
create policy notifications_select_own
on public.notifications
for select
to authenticated
using (
  (select auth.uid()) = recipient_id
  and not public.is_blocked(actor_id)
);

create policy notifications_update_own_read
on public.notifications
for update
to authenticated
using ((select auth.uid()) = recipient_id)
with check ((select auth.uid()) = recipient_id);

create or replace function private.guard_notification_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.is_client_role() then
    if new.recipient_id is distinct from old.recipient_id
       or new.actor_id is distinct from old.actor_id
       or new.kind is distinct from old.kind
       or new.post_id is distinct from old.post_id
       or new.comment_id is distinct from old.comment_id
       or new.created_at is distinct from old.created_at then
      raise exception 'only is_read can be updated on notifications' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.guard_notification_update() from public, anon, authenticated;

create trigger notifications_guard_immutable_fields
before update on public.notifications
for each row execute function private.guard_notification_update();

-- message_threads, direct_messages, message_reactions (participants only, not blocked)
create policy message_threads_select_participant
on public.message_threads
for select
to authenticated
using (
  (
    (select auth.uid()) = participant_low_id
    and not public.is_blocked(participant_high_id)
  ) or (
    (select auth.uid()) = participant_high_id
    and not public.is_blocked(participant_low_id)
  )
);

create policy direct_messages_select_participant
on public.direct_messages
for select
to authenticated
using (
  exists (
    select 1 from public.message_threads t
    where t.id = direct_messages.thread_id
      and (
        (t.participant_low_id = (select auth.uid()) and not public.is_blocked(t.participant_high_id))
        or (t.participant_high_id = (select auth.uid()) and not public.is_blocked(t.participant_low_id))
      )
  )
);

create policy direct_messages_insert_participant
on public.direct_messages
for insert
to authenticated
with check (
  (select auth.uid()) = sender_id
  and exists (
    select 1 from public.message_threads t
    where t.id = direct_messages.thread_id
      and (
        (t.participant_low_id = (select auth.uid()) and not public.is_blocked(t.participant_high_id))
        or (t.participant_high_id = (select auth.uid()) and not public.is_blocked(t.participant_low_id))
      )
  )
);

create policy message_reactions_select_participant
on public.message_reactions
for select
to authenticated
using (
  exists (
    select 1
    from public.direct_messages m
    join public.message_threads t on t.id = m.thread_id
    where m.id = message_reactions.message_id
      and (
        (t.participant_low_id = (select auth.uid()) and not public.is_blocked(t.participant_high_id))
        or (t.participant_high_id = (select auth.uid()) and not public.is_blocked(t.participant_low_id))
      )
  )
);

create policy message_reactions_insert_participant
on public.message_reactions
for insert
to authenticated
with check (
  (select auth.uid()) = user_id
  and exists (
    select 1
    from public.direct_messages m
    join public.message_threads t on t.id = m.thread_id
    where m.id = message_reactions.message_id
      and (
        (t.participant_low_id = (select auth.uid()) and not public.is_blocked(t.participant_high_id))
        or (t.participant_high_id = (select auth.uid()) and not public.is_blocked(t.participant_low_id))
      )
  )
);

create policy message_reactions_update_own
on public.message_reactions
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy message_reactions_delete_own
on public.message_reactions
for delete
to authenticated
using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Explicit least-privilege GRANTs (override Supabase default privileges)
-- ---------------------------------------------------------------------------

-- Strip default grants inherited from Supabase's roles.sql so anon has zero
-- table access and authenticated only gets explicit per-table verbs.
revoke all on all tables in schema public from public, anon, authenticated;
alter default privileges in schema public revoke all on tables from anon, authenticated;

-- Core tables from 0001
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.watches to authenticated;
grant select, insert on public.watch_valuations to authenticated;
grant select, insert, update, delete on public.wishlist_items to authenticated;
grant select on public.invites to authenticated;
grant select, insert, update, delete on public.friendships to authenticated;
grant select, insert, update, delete on public.feed_posts to authenticated;
grant select, insert on public.content_reports to authenticated;
grant select, insert, delete on public.user_blocks to authenticated;
grant select on public.entitlements to authenticated;
grant select, insert on public.events to authenticated;

-- New tables from 0002
grant select on public.watch_catalog to authenticated;
grant select on public.catalog_price_history to authenticated;
grant select, insert, update on public.user_settings to authenticated;
grant select, insert, update, delete on public.wear_logs to authenticated;
grant select, insert, delete on public.feed_post_likes to authenticated;
grant select, insert, delete on public.feed_comments to authenticated;
grant select, insert, delete on public.feed_comment_likes to authenticated;
grant select, insert, delete on public.follows to authenticated;
grant select, update on public.notifications to authenticated;
grant select on public.message_threads to authenticated;
grant select, insert on public.direct_messages to authenticated;
grant select, insert, delete on public.message_reactions to authenticated;
grant update (emoji) on public.message_reactions to authenticated;

-- ai_calls & webhook_events stay strictly service_role only.
grant select, insert, update, delete on all tables in schema public to service_role;

-- ---------------------------------------------------------------------------
-- Storage buckets & feed-photos policies
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('watch-photos', 'watch-photos', false, 10485760, array['image/png', 'image/jpeg', 'image/heic', 'image/webp']),
  ('feed-photos', 'feed-photos', false, 10485760, array['image/png', 'image/jpeg', 'image/heic', 'image/webp']),
  ('avatars', 'avatars', true, 5242880, array['image/png', 'image/jpeg', 'image/heic', 'image/webp'])
on conflict (id) do nothing;

create policy feed_photos_select_visible
on storage.objects
for select
to authenticated
using (
  bucket_id = 'feed-photos'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (
      (storage.foldername(name))[1] ~ '^[0-9a-fA-F-]{36}$'
      and not public.is_blocked(((storage.foldername(name))[1])::uuid)
    )
  )
);

create policy feed_photos_insert_own
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'feed-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy feed_photos_update_own
on storage.objects
for update
to authenticated
using (
  bucket_id = 'feed-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'feed-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy feed_photos_delete_own
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'feed-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

-- ---------------------------------------------------------------------------
-- Realtime publication for live 1:1 messaging and notifications
-- ---------------------------------------------------------------------------

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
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
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
    ) then
      alter publication supabase_realtime add table public.notifications;
    end if;
  end if;
end;
$$;
