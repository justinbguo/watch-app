-- Remembers each collector's own unlisted watches, so a rescan reuses its picture and price.
-- The row outlives the watch: deleting it from the collection keeps this memory.

create table public.scan_watch_memory (
  user_id uuid not null references auth.users (id) on delete cascade,
  -- `brand.name` in lowercase words, e.g. `timex.t80`. Only unlisted names are kept here.
  name_key text not null,
  brand text not null,
  name text not null,
  -- The collector's own private picture, in `watch-photos` under their folder.
  picture_path text,
  -- The dial color the price was found for. A price is reused only for the same dial.
  dial_color text,
  -- The last price found for this name and dial. Same shape as `watch_online_prices.estimate`.
  estimate jsonb,
  updated_at timestamptz not null default now(),
  primary key (user_id, name_key),
  constraint scan_watch_memory_key_chk check (name_key ~ '^[a-z0-9-]+\.[a-z0-9-]+$')
);

alter table public.scan_watch_memory enable row level security;

create policy scan_watch_memory_owner_select on public.scan_watch_memory
  for select to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.scan_watch_memory from public, anon, authenticated;
grant select on public.scan_watch_memory to authenticated;
grant select, insert, update, delete on public.scan_watch_memory to service_role;
