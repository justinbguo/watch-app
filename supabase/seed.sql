-- Idempotent TimeBox watch catalog seed (14 iconic + 28 extra references = 42 watches)
-- and 13-month sample price history. Never insert production user data here.

insert into public.watch_catalog (
  id, brand, model, line_name, reference, movement, case_size,
  artwork_style, estimated_market_value, currency, source, is_iconic
)
values
  ('rolex-submariner-124060', 'Rolex', 'Submariner', 'Submariner', '124060', 'Calibre 3230', '41 mm', 'submariner', 10850.00, 'USD', 'sample', true),
  ('omega-speedmaster-professional', 'Omega', 'Speedmaster Professional', 'Speedmaster', '310.30.42.50.01.001', 'Calibre 3861', '42 mm', 'speedmaster', 6400.00, 'USD', 'sample', true),
  ('tudor-black-bay-58', 'Tudor', 'Black Bay 58', 'Black Bay', 'M79030N-0001', 'MT5402', '39 mm', 'blackBay', 3650.00, 'USD', 'sample', true),
  ('cartier-santos-medium', 'Cartier', 'Santos Medium', 'Santos', 'WSSA0029', 'Calibre 1847 MC', '35 mm', 'santos', 7200.00, 'USD', 'sample', true),
  ('seiko-skx007', 'Seiko', 'SKX007', 'SKX', 'SKX007K2', '7S26', '42 mm', 'skx', 280.00, 'USD', 'sample', true),
  ('grand-seiko-snowflake', 'Grand Seiko', 'Snowflake', 'Snowflake', 'SBGA211', 'Spring Drive 9R65', '41 mm', 'generic', 5800.00, 'USD', 'sample', true),
  ('ap-royal-oak-15500', 'Audemars Piguet', 'Royal Oak 15500ST', 'Royal Oak', '15500ST.OO.1220ST.01', 'Calibre 4302', '41 mm', 'royalOak', 38500.00, 'USD', 'sample', true),
  ('breitling-navitimer', 'Breitling', 'Navitimer B01 Chronograph', 'Navitimer', 'AB0137211C1A1', 'Breitling 01', '43 mm', 'navitimer', 7800.00, 'USD', 'sample', true),
  ('casio-gshock-oak', 'Casio', 'G-Shock GA-2100', 'G-Shock', 'GA-2100-1A1', 'Carbon Core Guard', '45 mm', 'gshock', 99.00, 'USD', 'sample', true),
  ('iwc-portugieser', 'IWC', 'Portugieser Chronograph', 'Portugieser', 'IW371605', 'Calibre 69355', '41 mm', 'portugieser', 7450.00, 'USD', 'sample', true),
  ('jlc-reverso', 'Jaeger-LeCoultre', 'Reverso Classic', 'Reverso', 'Q2548440', 'Calibre 822', '24 mm', 'reverso', 6900.00, 'USD', 'sample', true),
  ('panerai-luminor', 'Panerai', 'Luminor Marina', 'Luminor', 'PAM01312', 'P.9010', '44 mm', 'luminor', 7100.00, 'USD', 'sample', true),
  ('patek-nautilus-5711', 'Patek Philippe', 'Nautilus 5711/1A', 'Nautilus', '5711/1A-010', 'Calibre 26-330 S C', '40 mm', 'nautilus', 124000.00, 'USD', 'sample', true),
  ('tag-heuer-monaco', 'TAG Heuer', 'Monaco Calibre 11', 'Monaco', 'CAW211P.FC6356', 'Calibre 11', '39 mm', 'monaco', 6400.00, 'USD', 'sample', true),
  ('rolex-submariner-126610ln', 'Rolex', 'Submariner', 'Submariner', '126610LN', 'Calibre 3235', '41 mm', 'submariner', 12800.00, 'USD', 'sample', false),
  ('rolex-datejust-126300', 'Rolex', 'Datejust', 'Datejust', '126300', 'Calibre 3235', '41 mm', 'generic', 8900.00, 'USD', 'sample', false),
  ('rolex-datejust-126334', 'Rolex', 'Datejust', 'Datejust', '126334', 'Calibre 3235', '41 mm', 'generic', 11500.00, 'USD', 'sample', false),
  ('rolex-daytona-126500ln', 'Rolex', 'Daytona', 'Daytona', '126500LN', 'Calibre 4131', '40 mm', 'generic', 31500.00, 'USD', 'sample', false),
  ('rolex-gmt-master-ii-126710blnr', 'Rolex', 'GMT-Master II', 'GMT-Master II', '126710BLNR', 'Calibre 3285', '40 mm', 'generic', 16500.00, 'USD', 'sample', false),
  ('omega-speedmaster-sapphire', 'Omega', 'Speedmaster Professional', 'Speedmaster', '310.30.42.50.01.002', 'Calibre 3861', '42 mm', 'speedmaster', 7100.00, 'USD', 'sample', false),
  ('omega-seamaster-300m', 'Omega', 'Seamaster Diver 300M', 'Seamaster', '210.30.42.20.01.001', 'Calibre 8800', '42 mm', 'generic', 5200.00, 'USD', 'sample', false),
  ('omega-constellation-39', 'Omega', 'Constellation', 'Constellation', '131.10.39.20.02.001', 'Calibre 8800', '39 mm', 'generic', 6100.00, 'USD', 'sample', false),
  ('tudor-black-bay-79230n', 'Tudor', 'Black Bay', 'Black Bay', '79230N', 'MT5602', '41 mm', 'blackBay', 3450.00, 'USD', 'sample', false),
  ('tudor-pelagos-25600tn', 'Tudor', 'Pelagos', 'Pelagos', '25600TN', 'MT5612', '42 mm', 'generic', 4300.00, 'USD', 'sample', false),
  ('patek-nautilus-5711-014', 'Patek Philippe', 'Nautilus 5711/1A', 'Nautilus', '5711/1A-014', 'Calibre 26-330 S C', '40 mm', 'nautilus', 118000.00, 'USD', 'sample', false),
  ('patek-aquanaut-5167a', 'Patek Philippe', 'Aquanaut', 'Aquanaut', '5167A-001', 'Calibre 26-330 S C', '40 mm', 'generic', 64000.00, 'USD', 'sample', false),
  ('patek-calatrava-5227g', 'Patek Philippe', 'Calatrava', 'Calatrava', '5227G-001', 'Calibre 26-330 S C', '39 mm', 'generic', 39000.00, 'USD', 'sample', false),
  ('ap-royal-oak-15500-blue', 'Audemars Piguet', 'Royal Oak 15500ST', 'Royal Oak', '15500ST.OO.1220ST.03', 'Calibre 4302', '41 mm', 'royalOak', 40500.00, 'USD', 'sample', false),
  ('ap-royal-oak-offshore', 'Audemars Piguet', 'Royal Oak Offshore', 'Royal Oak Offshore', '26470ST.OO.A027CA.01', 'Calibre 3126/3840', '42 mm', 'generic', 28500.00, 'USD', 'sample', false),
  ('cartier-santos-large', 'Cartier', 'Santos Large', 'Santos', 'WSSA0018', 'Calibre 1847 MC', '39.8 mm', 'santos', 7800.00, 'USD', 'sample', false),
  ('cartier-tank-must', 'Cartier', 'Tank Must', 'Tank', 'WSTA0041', 'Quartz', '33.7 mm', 'generic', 3200.00, 'USD', 'sample', false),
  ('seiko-5-sports-srpd55', 'Seiko', '5 Sports', '5 Sports', 'SRPD55K1', '4R36', '42.5 mm', 'generic', 275.00, 'USD', 'sample', false),
  ('seiko-presage-srpb41', 'Seiko', 'Presage', 'Presage', 'SRPB41J1', '4R35', '40.5 mm', 'generic', 420.00, 'USD', 'sample', false),
  ('grand-seiko-heritage-sbgh273', 'Grand Seiko', 'Heritage', 'Heritage', 'SBGH273', 'Calibre 9S85', '40 mm', 'generic', 6200.00, 'USD', 'sample', false),
  ('grand-seiko-evolution-9', 'Grand Seiko', 'Evolution 9', 'Evolution 9', 'SLGA009', 'Spring Drive 9RA2', '40 mm', 'generic', 9800.00, 'USD', 'sample', false),
  ('breitling-navitimer-46', 'Breitling', 'Navitimer B01 Chronograph', 'Navitimer', 'AB0137211B1A1', 'Breitling 01', '46 mm', 'navitimer', 8200.00, 'USD', 'sample', false),
  ('breitling-superocean', 'Breitling', 'Superocean', 'Superocean', 'A17376211B1A1', 'Breitling 17', '42 mm', 'generic', 4550.00, 'USD', 'sample', false),
  ('casio-gshock-gm2100', 'Casio', 'G-Shock GM-2100', 'G-Shock', 'GM-2100-1A', 'Carbon Core Guard', '44 mm', 'gshock', 149.00, 'USD', 'sample', false),
  ('iwc-portugieser-automatic', 'IWC', 'Portugieser Automatic', 'Portugieser', 'IW500705', 'Calibre 52010', '42.3 mm', 'portugieser', 11500.00, 'USD', 'sample', false),
  ('jlc-reverso-tribute', 'Jaeger-LeCoultre', 'Reverso Tribute', 'Reverso', 'Q713842J', 'Calibre 822', '27.4 mm', 'reverso', 9800.00, 'USD', 'sample', false),
  ('panerai-luminor-due', 'Panerai', 'Luminor Due', 'Luminor', 'PAM01274', 'P.900', '42 mm', 'luminor', 6400.00, 'USD', 'sample', false),
  ('tag-heuer-carrera', 'TAG Heuer', 'Carrera', 'Carrera', 'CBS2210.FC6534', 'Calibre TH20-00', '39 mm', 'generic', 5750.00, 'USD', 'sample', false)
on conflict (id) do update
  set brand = excluded.brand,
      model = excluded.model,
      line_name = excluded.line_name,
      reference = excluded.reference,
      movement = excluded.movement,
      case_size = excluded.case_size,
      artwork_style = excluded.artwork_style,
      estimated_market_value = excluded.estimated_market_value,
      is_iconic = excluded.is_iconic,
      updated_at = now();

-- Deterministic 13-month sample price history per catalog watch.
insert into public.catalog_price_history (catalog_id, valued_at, estimated_value, currency, source, is_sample)
select
  wc.id,
  (date_trunc('month', current_date) - ((12 - gs.m) || ' months')::interval)::date as valued_at,
  case
    when gs.m = 12 then wc.estimated_market_value
    else greatest(
      10.00,
      round(
        wc.estimated_market_value
        * (1 + (((abs(hashtext(wc.id || ':' || gs.m::text)) % 9) - 4) * 0.008) + ((gs.m - 6) * 0.003)),
        2
      )
    )
  end as estimated_value,
  wc.currency,
  'sample',
  true
from public.watch_catalog wc
cross join generate_series(0, 12) as gs(m)
on conflict (catalog_id, valued_at, source) do update
  set estimated_value = excluded.estimated_value;

-- Deterministic WatchCharts-lite market cache for the bundled catalog.
select public.seed_bundled_market_prices();
