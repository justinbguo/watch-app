-- Curated model facts. Scans show one when it is present. Nothing here is AI-generated.

alter table public.watch_models
  add column if not exists fun_fact text;

update public.watch_models set fun_fact = 'Rolex introduced the Submariner in 1953 as its first dive watch.'
  where id = 'rolex-submariner' and fun_fact is null;
update public.watch_models set fun_fact = 'NASA qualified the Speedmaster for spaceflight in 1965.'
  where id = 'omega-speedmaster-professional' and fun_fact is null;
update public.watch_models set fun_fact = 'The Black Bay 58 takes its name from Tudor dive watches of the 1950s.'
  where id = 'tudor-black-bay-58' and fun_fact is null;
