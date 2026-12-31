begin;
select plan(7);

select has_function('public', 'match_watch_candidates', array['text', 'text[]', 'text[]'], 'candidate RPC exists');
select has_function('public', 'recompute_price_groups', 'price group recompute exists');

select is(
  jsonb_array_length(public.match_watch_candidates('', '{}', '{}') -> 'models'),
  0,
  'no brand returns no candidates'
);

select ok(
  jsonb_array_length(public.match_watch_candidates('Rolex', array['Submariner'], array['124060']) -> 'models') >= 1,
  'Rolex candidates include models'
);

select ok(
  exists (
    select 1
    from jsonb_array_elements(public.match_watch_candidates('Rolex', array['Submariner'], array['124060']) -> 'references') r
    where r ->> 'reference' ilike '%124060%'
  ),
  'reference 124060 is in the Rolex candidate set'
);

select ok(public.recompute_price_groups() >= 0, 'price groups recompute');

select ok(
  (select count(*) from public.watch_references where model_id = 'rolex-submariner' and price_group_id is not null) >= 1,
  'Submariner versions receive a price group'
);

select * from finish();
rollback;
