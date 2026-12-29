-- A picked reference is text, because most real references are not on our list yet.

alter table public.watch_scans
  add column chosen_reference text check (chosen_reference is null or char_length(chosen_reference) between 3 and 30);

-- The caller checks that several sellers print this reference on this model.
-- Returns true when the list changed.
create function public.add_known_reference(p_model_id text, p_reference text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_model public.watch_models;
  v_key text := regexp_replace(lower(p_reference), '[^a-z0-9]', '', 'g');
  v_changed integer;
begin
  select * into v_model from public.watch_models where id = p_model_id;
  if v_model.id is null or char_length(v_key) < 3 then
    return false;
  end if;
  -- 116610-LN and 116610LN are one reference.
  if exists (
    select 1 from public.watch_references r
    where r.model_id is not null
      and lower(r.brand) = lower(v_model.brand)
      and regexp_replace(lower(r.reference_number), '[^a-z0-9]', '', 'g') = v_key
  ) then
    return false;
  end if;
  -- Dial and metal stay unknown: sellers confirmed the number, not the look.
  insert into public.watch_references as r (id, brand, model, reference_number, model_id)
  values (v_model.id || '-ref-' || v_key, v_model.brand, v_model.name, upper(p_reference), v_model.id)
  on conflict (lower(brand), lower(reference_number)) do update
    set model_id = excluded.model_id
    where r.model_id is null;
  get diagnostics v_changed = row_count;
  return v_changed > 0;
end;
$$;

revoke all on function public.add_known_reference(text, text) from public, anon, authenticated;
grant execute on function public.add_known_reference(text, text) to service_role;
