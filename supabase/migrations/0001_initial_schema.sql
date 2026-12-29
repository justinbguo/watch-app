-- Watch App initial schema.
-- Core tables: profiles, watches, watch_valuations, wishlist_items, invites,
-- friendships, feed_posts, content_reports, user_blocks, entitlements, events.
-- RLS is enabled on every public table. Entitlements are writable only by the service role.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  avatar_url text,
  bio text,
  invite_code text not null unique default encode(extensions.gen_random_bytes(6), 'hex'),
  onboarding_watch_count text,
  favorite_makers text[] not null default '{}',
  preferred_price_min numeric(12, 2),
  preferred_price_max numeric(12, 2),
  preferred_case_width_mm numeric(5, 1),
  preferred_colors text[] not null default '{}',
  show_collection_value boolean not null default false,
  feed_unlocked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_price_range_chk check (
    preferred_price_min is null
    or preferred_price_max is null
    or preferred_price_min <= preferred_price_max
  )
);

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- watches
-- ---------------------------------------------------------------------------

create table public.watches (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  brand text,
  model text,
  reference text,
  cost numeric(12, 2),
  month_bought date,
  has_box boolean,
  has_papers boolean,
  condition text,
  personal_notes text,
  photo_paths text[] not null default '{}',
  identification_status text not null default 'pending'
    check (identification_status in ('pending', 'identified', 'manual', 'failed')),
  identification_confidence numeric(4, 3)
    check (
      identification_confidence is null
      or (identification_confidence >= 0 and identification_confidence <= 1)
    ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index watches_user_id_idx on public.watches (user_id);
create index watches_user_id_created_at_idx on public.watches (user_id, created_at desc);

create trigger watches_set_updated_at
before update on public.watches
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- watch_valuations
-- ---------------------------------------------------------------------------

create table public.watch_valuations (
  id uuid primary key default gen_random_uuid(),
  watch_id uuid not null references public.watches (id) on delete cascade,
  valued_at timestamptz not null default now(),
  estimated_value numeric(12, 2) not null,
  currency text not null default 'USD',
  source text not null default 'sample',
  is_sample boolean not null default true,
  created_at timestamptz not null default now()
);

create index watch_valuations_watch_id_valued_at_idx
  on public.watch_valuations (watch_id, valued_at desc);

-- ---------------------------------------------------------------------------
-- wishlist_items
-- ---------------------------------------------------------------------------

create table public.wishlist_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  brand text,
  model text,
  reference text,
  photo_url text,
  estimated_price numeric(12, 2),
  rating smallint check (rating is null or (rating >= 1 and rating <= 10)),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index wishlist_items_user_id_idx on public.wishlist_items (user_id);

create trigger wishlist_items_set_updated_at
before update on public.wishlist_items
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- invites
-- ---------------------------------------------------------------------------

create table public.invites (
  id uuid primary key default gen_random_uuid(),
  inviter_id uuid not null references public.profiles (id) on delete cascade,
  invitee_id uuid references public.profiles (id) on delete set null,
  invite_code text not null,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'expired')),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  constraint invites_no_self_invite_chk check (invitee_id is null or invitee_id <> inviter_id)
);

create index invites_inviter_id_idx on public.invites (inviter_id);
create index invites_invitee_id_idx on public.invites (invitee_id);
create unique index invites_inviter_invitee_uidx
  on public.invites (inviter_id, invitee_id)
  where invitee_id is not null;

-- ---------------------------------------------------------------------------
-- friendships
-- ---------------------------------------------------------------------------

create table public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint friendships_no_self_chk check (requester_id <> addressee_id),
  constraint friendships_pair_uidx unique (requester_id, addressee_id)
);

create index friendships_requester_id_idx on public.friendships (requester_id);
create index friendships_addressee_id_idx on public.friendships (addressee_id);

create trigger friendships_set_updated_at
before update on public.friendships
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- feed_posts
-- ---------------------------------------------------------------------------

create table public.feed_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles (id) on delete cascade,
  watch_id uuid references public.watches (id) on delete set null,
  wishlist_item_id uuid references public.wishlist_items (id) on delete set null,
  image_url text,
  rating smallint check (rating is null or (rating >= 1 and rating <= 10)),
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index feed_posts_author_id_idx on public.feed_posts (author_id);
create index feed_posts_created_at_idx on public.feed_posts (created_at desc);
create index feed_posts_watch_id_idx on public.feed_posts (watch_id);
create index feed_posts_wishlist_item_id_idx on public.feed_posts (wishlist_item_id);

create trigger feed_posts_set_updated_at
before update on public.feed_posts
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- content_reports
-- ---------------------------------------------------------------------------

create table public.content_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id) on delete cascade,
  target_type text not null check (target_type in ('post', 'comment', 'message', 'profile')),
  target_id uuid not null,
  reason text not null,
  details text,
  status text not null default 'open'
    check (status in ('open', 'reviewing', 'resolved', 'dismissed')),
  created_at timestamptz not null default now()
);

create index content_reports_reporter_id_idx on public.content_reports (reporter_id);
create index content_reports_status_idx on public.content_reports (status);

-- ---------------------------------------------------------------------------
-- user_blocks
-- ---------------------------------------------------------------------------

create table public.user_blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_no_self_chk check (blocker_id <> blocked_id)
);

create index user_blocks_blocked_id_idx on public.user_blocks (blocked_id);

-- ---------------------------------------------------------------------------
-- entitlements (server source of truth; clients read only)
-- ---------------------------------------------------------------------------

create table public.entitlements (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  tier text not null default 'free' check (tier in ('free', 'standard', 'premium')),
  status text not null default 'active'
    check (status in ('active', 'trialing', 'expired', 'canceled')),
  product_id text,
  expires_at timestamptz,
  source text not null default 'system',
  updated_at timestamptz not null default now()
);

create trigger entitlements_set_updated_at
before update on public.entitlements
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- events
-- ---------------------------------------------------------------------------

create table public.events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles (id) on delete set null,
  name text not null,
  properties jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index events_user_id_created_at_idx on public.events (user_id, created_at desc);
create index events_name_created_at_idx on public.events (name, created_at desc);


-- ---------------------------------------------------------------------------
-- Access helpers (created after tables they read)
-- ---------------------------------------------------------------------------

create or replace function public.is_blocked(other_id uuid)
returns boolean
language sql
stable
security invoker
set search_path = public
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
set search_path = public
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
set search_path = public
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

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1))
  );
  insert into public.entitlements (user_id, tier, status)
  values (new.id, 'free', 'active');
  return new;
end;
$$;

revoke all on function private.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function private.handle_new_user();

-- ---------------------------------------------------------------------------
-- Grants (required now that new public tables are not auto-exposed)
-- ---------------------------------------------------------------------------

grant usage on schema public to anon, authenticated, service_role;

grant select on public.profiles to authenticated;
grant insert, update on public.profiles to authenticated;

grant select, insert, update, delete on public.watches to authenticated;
grant select on public.watch_valuations to authenticated;
grant select, insert, update, delete on public.wishlist_items to authenticated;
grant select, insert, update on public.invites to authenticated;
grant select, insert, update, delete on public.friendships to authenticated;
grant select, insert, update, delete on public.feed_posts to authenticated;
grant select, insert on public.content_reports to authenticated;
grant select, insert, delete on public.user_blocks to authenticated;
grant select on public.entitlements to authenticated;
grant select, insert on public.events to authenticated;

grant select, insert, update, delete on all tables in schema public to service_role;

grant execute on function public.is_blocked(uuid) to authenticated;
grant execute on function public.accepted_invite_count(uuid) to authenticated;
grant execute on function public.feed_is_unlocked(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.watches enable row level security;
alter table public.watch_valuations enable row level security;
alter table public.wishlist_items enable row level security;
alter table public.invites enable row level security;
alter table public.friendships enable row level security;
alter table public.feed_posts enable row level security;
alter table public.content_reports enable row level security;
alter table public.user_blocks enable row level security;
alter table public.entitlements enable row level security;
alter table public.events enable row level security;

-- profiles: signed-in users can read profiles that are not blocked; owners write their row.
create policy profiles_select_authenticated
on public.profiles
for select
to authenticated
using (
  (select auth.uid()) is not null
  and not public.is_blocked(id)
);

create policy profiles_insert_own
on public.profiles
for insert
to authenticated
with check ((select auth.uid()) = id);

create policy profiles_update_own
on public.profiles
for update
to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

-- watches: owners manage their collection; others may see watches on a readable profile.
create policy watches_select_visible
on public.watches
for select
to authenticated
using (
  (select auth.uid()) = user_id
  or (
    not public.is_blocked(user_id)
    and exists (select 1 from public.profiles p where p.id = watches.user_id)
  )
);

create policy watches_insert_own
on public.watches
for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy watches_update_own
on public.watches
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy watches_delete_own
on public.watches
for delete
to authenticated
using ((select auth.uid()) = user_id);

-- valuations: owner always; others only when the owner shares collection value.
create policy watch_valuations_select_visible
on public.watch_valuations
for select
to authenticated
using (
  exists (
    select 1
    from public.watches w
    join public.profiles p on p.id = w.user_id
    where w.id = watch_valuations.watch_id
      and (
        w.user_id = (select auth.uid())
        or (
          p.show_collection_value
          and not public.is_blocked(w.user_id)
        )
      )
  )
);

-- wishlist: owner only
create policy wishlist_items_select_own
on public.wishlist_items
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy wishlist_items_insert_own
on public.wishlist_items
for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy wishlist_items_update_own
on public.wishlist_items
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy wishlist_items_delete_own
on public.wishlist_items
for delete
to authenticated
using ((select auth.uid()) = user_id);

-- invites: inviter manages; invitee can read invites addressed to them
create policy invites_select_involved
on public.invites
for select
to authenticated
using (
  (select auth.uid()) = inviter_id
  or (select auth.uid()) = invitee_id
);

create policy invites_insert_own
on public.invites
for insert
to authenticated
with check ((select auth.uid()) = inviter_id);

create policy invites_update_involved
on public.invites
for update
to authenticated
using (
  (select auth.uid()) = inviter_id
  or (select auth.uid()) = invitee_id
)
with check (
  (select auth.uid()) = inviter_id
  or (select auth.uid()) = invitee_id
);

-- friendships: either party can read; requester creates; either party updates/deletes
create policy friendships_select_involved
on public.friendships
for select
to authenticated
using (
  (select auth.uid()) = requester_id
  or (select auth.uid()) = addressee_id
);

create policy friendships_insert_requester
on public.friendships
for insert
to authenticated
with check (
  (select auth.uid()) = requester_id
  and not public.is_blocked(addressee_id)
);

create policy friendships_update_involved
on public.friendships
for update
to authenticated
using (
  (select auth.uid()) = requester_id
  or (select auth.uid()) = addressee_id
)
with check (
  (select auth.uid()) = requester_id
  or (select auth.uid()) = addressee_id
);

create policy friendships_delete_involved
on public.friendships
for delete
to authenticated
using (
  (select auth.uid()) = requester_id
  or (select auth.uid()) = addressee_id
);

-- feed: authors always; others need an unlocked feed and no block
create policy feed_posts_select_visible
on public.feed_posts
for select
to authenticated
using (
  (select auth.uid()) = author_id
  or (
    public.feed_is_unlocked((select auth.uid()))
    and not public.is_blocked(author_id)
  )
);

create policy feed_posts_insert_own_unlocked
on public.feed_posts
for insert
to authenticated
with check (
  (select auth.uid()) = author_id
  and public.feed_is_unlocked((select auth.uid()))
);

create policy feed_posts_update_own
on public.feed_posts
for update
to authenticated
using ((select auth.uid()) = author_id)
with check ((select auth.uid()) = author_id);

create policy feed_posts_delete_own
on public.feed_posts
for delete
to authenticated
using ((select auth.uid()) = author_id);

-- reports: reporter can file and read their own reports
create policy content_reports_select_own
on public.content_reports
for select
to authenticated
using ((select auth.uid()) = reporter_id);

create policy content_reports_insert_own
on public.content_reports
for insert
to authenticated
with check ((select auth.uid()) = reporter_id);

-- blocks: either party can read the row so is_blocked() can hide content both ways
create policy user_blocks_select_involved
on public.user_blocks
for select
to authenticated
using (
  (select auth.uid()) = blocker_id
  or (select auth.uid()) = blocked_id
);

create policy user_blocks_insert_own
on public.user_blocks
for insert
to authenticated
with check ((select auth.uid()) = blocker_id);

create policy user_blocks_delete_own
on public.user_blocks
for delete
to authenticated
using ((select auth.uid()) = blocker_id);

-- entitlements: owner reads; writes happen with the service role only
create policy entitlements_select_own
on public.entitlements
for select
to authenticated
using ((select auth.uid()) = user_id);

-- events: users insert and read their own events
create policy events_select_own
on public.events
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy events_insert_own
on public.events
for insert
to authenticated
with check (
  user_id is null
  or (select auth.uid()) = user_id
);

-- ---------------------------------------------------------------------------
-- Storage policies
-- ---------------------------------------------------------------------------

create policy watch_photos_select_own
on storage.objects
for select
to authenticated
using (
  bucket_id = 'watch-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy watch_photos_insert_own
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'watch-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy watch_photos_update_own
on storage.objects
for update
to authenticated
using (
  bucket_id = 'watch-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'watch-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy watch_photos_delete_own
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'watch-photos'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy avatars_select_public
on storage.objects
for select
to authenticated, anon
using (bucket_id = 'avatars');

create policy avatars_insert_own
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy avatars_update_own
on storage.objects
for update
to authenticated
using (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy avatars_delete_own
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
