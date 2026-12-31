-- Free collectors see the collection total once, then prices lock until they upgrade.
-- The reveal timestamp is server-owned so it happens once per user.

alter table public.user_settings
  add column if not exists collection_value_revealed_at timestamptz;

create or replace function private.protect_collection_value_reveal()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE'
     and new.collection_value_revealed_at is distinct from old.collection_value_revealed_at
     and private.is_client_role()
     and coalesce(current_setting('app.allow_collection_value_reveal', true), '') <> 'on' then
    raise exception 'collection_value_revealed_at is managed by the server' using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function private.protect_collection_value_reveal() from public, anon, authenticated;

drop trigger if exists user_settings_protect_collection_value_reveal on public.user_settings;
create trigger user_settings_protect_collection_value_reveal
before update on public.user_settings
for each row execute function private.protect_collection_value_reveal();

create or replace function public.reveal_collection_value()
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_revealed timestamptz;
begin
  if v_uid is null then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  perform set_config('app.allow_collection_value_reveal', 'on', true);
  update public.user_settings
  set collection_value_revealed_at = coalesce(collection_value_revealed_at, now())
  where user_id = v_uid
  returning collection_value_revealed_at into v_revealed;
  perform set_config('app.allow_collection_value_reveal', 'off', true);

  return v_revealed;
end;
$$;

revoke all on function public.reveal_collection_value() from public, anon;
grant execute on function public.reveal_collection_value() to authenticated;
