-- TB-19 model-first scan: canonical models, reference facts, saved scans,
-- shared generated pictures, a review queue, and sub-cent AI costs.

-- ---------------------------------------------------------------------------
-- watch_models: the names a scan can answer with
-- ---------------------------------------------------------------------------

create table public.watch_models (
  id text primary key,
  brand text not null,
  name text not null,
  aliases text[] not null default '{}',
  rank smallint not null check (rank between 0 and 2),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index watch_models_brand_idx on public.watch_models (brand);

create trigger watch_models_set_updated_at
before update on public.watch_models
for each row execute function public.set_updated_at();

-- BEGIN GENERATED watch_models
-- From supabase/functions/_shared/scan/models.ts by supabase/scripts/model-seed.ts.
insert into public.watch_models (id, brand, name, aliases, rank)
values
  ('rolex-oyster-perpetual', 'Rolex', 'Oyster Perpetual', array['OP', 'Oyster Perpetual No Date'], 0),
  ('rolex-date', 'Rolex', 'Date', array['Oyster Perpetual Date'], 0),
  ('rolex-submariner', 'Rolex', 'Submariner', array['Submariner Date', 'Hulk', 'Kermit', 'Starbucks', 'Smurf', 'Bluesy'], 1),
  ('rolex-sea-dweller', 'Rolex', 'Sea-Dweller', array['Double Red Sea-Dweller', 'Sea-Dweller 4000'], 1),
  ('rolex-deepsea', 'Rolex', 'Deepsea', array['Sea-Dweller Deepsea', 'Deepsea Sea-Dweller', 'Deepsea Challenge'], 2),
  ('rolex-gmt-master', 'Rolex', 'GMT-Master', '{}', 1),
  ('rolex-gmt-master-ii', 'Rolex', 'GMT-Master II', array['GMT-Master 2', 'Batman', 'Batgirl', 'Sprite', 'Bruce Wayne', 'Fat Lady'], 2),
  ('rolex-daytona', 'Rolex', 'Daytona', array['Cosmograph Daytona', 'Cosmograph', 'Paul Newman'], 1),
  ('rolex-explorer', 'Rolex', 'Explorer', '{}', 1),
  ('rolex-explorer-ii', 'Rolex', 'Explorer II', array['Explorer 2'], 2),
  ('rolex-air-king', 'Rolex', 'Air-King', array['Air-King Date', 'Oyster Perpetual Air-King'], 1),
  ('rolex-milgauss', 'Rolex', 'Milgauss', '{}', 1),
  ('rolex-yacht-master', 'Rolex', 'Yacht-Master', '{}', 1),
  ('rolex-yacht-master-ii', 'Rolex', 'Yacht-Master II', array['Yacht-Master 2'], 2),
  ('rolex-sky-dweller', 'Rolex', 'Sky-Dweller', '{}', 1),
  ('rolex-land-dweller', 'Rolex', 'Land-Dweller', '{}', 1),
  ('rolex-day-date', 'Rolex', 'Day-Date', array['President', 'Day-Date President'], 1),
  ('rolex-datejust', 'Rolex', 'Datejust', array['Oyster Perpetual Datejust'], 1),
  ('rolex-lady-datejust', 'Rolex', 'Lady-Datejust', array['Ladies Datejust', 'Oyster Perpetual Lady-Datejust'], 2),
  ('rolex-pearlmaster', 'Rolex', 'Pearlmaster', array['Datejust Pearlmaster'], 2),
  ('rolex-turn-o-graph', 'Rolex', 'Turn-O-Graph', array['Thunderbird', 'Datejust Turn-O-Graph'], 2),
  ('rolex-oysterquartz', 'Rolex', 'Oysterquartz', array['Datejust Oysterquartz', 'Day-Date Oysterquartz'], 2),
  ('rolex-oysterdate-precision', 'Rolex', 'Oysterdate Precision', array['Oysterdate'], 1),
  ('rolex-bubbleback', 'Rolex', 'Bubbleback', '{}', 1),
  ('rolex-cellini', 'Rolex', 'Cellini', '{}', 1),
  ('rolex-prince', 'Rolex', 'Prince', array['Cellini Prince'], 1),
  ('rolex-perpetual-1908', 'Rolex', 'Perpetual 1908', array['1908'], 1),
  ('rolex-king-midas', 'Rolex', 'King Midas', '{}', 1),
  ('omega-speedmaster', 'Omega', 'Speedmaster', array['Speedy'], 0),
  ('omega-speedmaster-professional', 'Omega', 'Speedmaster Professional', array['Moonwatch', 'Speedmaster Moonwatch', 'Speedy Pro', 'Speedmaster Moonwatch Professional', 'Speedmaster Professional Moonwatch'], 1),
  ('omega-speedmaster-reduced', 'Omega', 'Speedmaster Reduced', array['Speedmaster Automatic Reduced'], 2),
  ('omega-speedmaster-date', 'Omega', 'Speedmaster Date', '{}', 2),
  ('omega-speedmaster-day-date', 'Omega', 'Speedmaster Day-Date', array['Speedmaster Triple Date', 'Speedmaster Triple Calendar'], 2),
  ('omega-speedmaster-racing', 'Omega', 'Speedmaster Racing', '{}', 2),
  ('omega-speedmaster-57', 'Omega', 'Speedmaster ''57', array['Speedmaster 1957'], 2),
  ('omega-speedmaster-moonphase', 'Omega', 'Speedmaster Moonphase', array['Speedmaster Professional Moonphase'], 2),
  ('omega-speedmaster-dark-side-of-the-moon', 'Omega', 'Speedmaster Dark Side of the Moon', array['Dark Side of the Moon', 'DSOTM', 'Grey Side of the Moon', 'White Side of the Moon'], 2),
  ('omega-speedmaster-first-omega-in-space', 'Omega', 'Speedmaster First Omega in Space', array['First Omega in Space', 'FOIS'], 2),
  ('omega-speedmaster-mark-ii', 'Omega', 'Speedmaster Mark II', array['Speedmaster Professional Mark II', 'Mark II'], 2),
  ('omega-speedmaster-x-33', 'Omega', 'Speedmaster X-33', array['X-33', 'Speedmaster Professional X-33', 'Skywalker X-33'], 2),
  ('omega-speedmaster-chronoscope', 'Omega', 'Speedmaster Chronoscope', array['Chronoscope'], 2),
  ('omega-speedmaster-broad-arrow', 'Omega', 'Speedmaster Broad Arrow', array['Broad Arrow'], 2),
  ('omega-speedmaster-38', 'Omega', 'Speedmaster 38', '{}', 2),
  ('omega-seamaster', 'Omega', 'Seamaster', '{}', 0),
  ('omega-seamaster-diver-300m', 'Omega', 'Seamaster Diver 300M', array['Seamaster 300M', 'Diver 300M', 'Seamaster Professional', 'SMP', 'Seamaster Professional 300M', 'Seamaster Professional Diver 300M', 'Bond Seamaster'], 1),
  ('omega-seamaster-300', 'Omega', 'Seamaster 300', array['Seamaster 300 Heritage'], 2),
  ('omega-seamaster-planet-ocean', 'Omega', 'Seamaster Planet Ocean', array['Planet Ocean', 'Seamaster Professional Planet Ocean'], 2),
  ('omega-seamaster-aqua-terra', 'Omega', 'Seamaster Aqua Terra', array['Aqua Terra'], 2),
  ('omega-seamaster-ploprof', 'Omega', 'Seamaster Ploprof', array['Ploprof', 'Seamaster Professional Ploprof'], 2),
  ('omega-seamaster-bullhead', 'Omega', 'Seamaster Bullhead', array['Bullhead'], 2),
  ('omega-seamaster-120m', 'Omega', 'Seamaster 120M', array['Seamaster 120'], 2),
  ('omega-seamaster-cosmic', 'Omega', 'Seamaster Cosmic', array['Cosmic'], 2),
  ('omega-seamaster-de-ville', 'Omega', 'Seamaster De Ville', '{}', 2),
  ('omega-railmaster', 'Omega', 'Railmaster', array['Seamaster Railmaster'], 2),
  ('omega-constellation', 'Omega', 'Constellation', array['Connie', 'Constellation Manhattan'], 1),
  ('omega-constellation-observatory', 'Omega', 'Constellation Observatory', '{}', 2),
  ('omega-globemaster', 'Omega', 'Globemaster', array['Constellation Globemaster'], 2),
  ('omega-de-ville', 'Omega', 'De Ville', '{}', 1),
  ('omega-de-ville-prestige', 'Omega', 'De Ville Prestige', '{}', 2),
  ('omega-de-ville-tresor', 'Omega', 'De Ville Trésor', array['Trésor'], 2),
  ('omega-de-ville-hour-vision', 'Omega', 'De Ville Hour Vision', array['Hour Vision'], 2),
  ('omega-ladymatic', 'Omega', 'Ladymatic', array['De Ville Ladymatic'], 2),
  ('omega-dynamic', 'Omega', 'Dynamic', '{}', 1),
  ('omega-geneve', 'Omega', 'Genève', '{}', 1),
  ('omega-flightmaster', 'Omega', 'Flightmaster', '{}', 1),
  ('omega-chronostop', 'Omega', 'Chronostop', '{}', 1),
  ('tudor-heritage', 'Tudor', 'Heritage', '{}', 0),
  ('tudor-classic', 'Tudor', 'Classic', '{}', 0),
  ('tudor-black-bay', 'Tudor', 'Black Bay', array['Heritage Black Bay'], 1),
  ('tudor-black-bay-58', 'Tudor', 'Black Bay 58', array['Black Bay Fifty-Eight', 'BB58'], 2),
  ('tudor-black-bay-54', 'Tudor', 'Black Bay 54', array['Black Bay Fifty-Four', 'BB54'], 2),
  ('tudor-black-bay-68', 'Tudor', 'Black Bay 68', array['Black Bay Sixty-Eight', 'BB68'], 2),
  ('tudor-black-bay-pro', 'Tudor', 'Black Bay Pro', '{}', 2),
  ('tudor-black-bay-gmt', 'Tudor', 'Black Bay GMT', '{}', 2),
  ('tudor-black-bay-58-gmt', 'Tudor', 'Black Bay 58 GMT', array['Black Bay Fifty-Eight GMT'], 2),
  ('tudor-black-bay-chrono', 'Tudor', 'Black Bay Chrono', array['Black Bay Chronograph'], 2),
  ('tudor-black-bay-p01', 'Tudor', 'Black Bay P01', array['P01'], 2),
  ('tudor-pelagos', 'Tudor', 'Pelagos', '{}', 1),
  ('tudor-pelagos-fxd', 'Tudor', 'Pelagos FXD', array['FXD'], 2),
  ('tudor-pelagos-ultra', 'Tudor', 'Pelagos Ultra', '{}', 2),
  ('tudor-ranger', 'Tudor', 'Ranger', array['Heritage Ranger'], 1),
  ('tudor-north-flag', 'Tudor', 'North Flag', '{}', 1),
  ('tudor-royal', 'Tudor', 'Royal', '{}', 1),
  ('tudor-1926', 'Tudor', '1926', '{}', 1),
  ('tudor-style', 'Tudor', 'Style', '{}', 1),
  ('tudor-glamour', 'Tudor', 'Glamour', '{}', 1),
  ('tudor-clair-de-rose', 'Tudor', 'Clair de Rose', '{}', 1),
  ('tudor-heritage-chrono', 'Tudor', 'Heritage Chrono', array['Heritage Chronograph'], 1),
  ('tudor-heritage-advisor', 'Tudor', 'Heritage Advisor', array['Advisor'], 1),
  ('tudor-fastrider', 'Tudor', 'Fastrider', '{}', 1),
  ('tudor-grantour', 'Tudor', 'Grantour', '{}', 1),
  ('tudor-submariner', 'Tudor', 'Submariner', array['Prince Submariner', 'Prince Oysterdate Submariner'], 1),
  ('tudor-prince-date', 'Tudor', 'Prince Date', array['Prince Oysterdate', 'Prince Date-Day', 'Oyster Prince Date'], 1),
  ('tudor-oyster-prince', 'Tudor', 'Oyster Prince', '{}', 1),
  ('tudor-oysterdate-chronograph', 'Tudor', 'Oysterdate Chronograph', array['Monte Carlo'], 2),
  ('tudor-prince-date-chronograph', 'Tudor', 'Prince Date Chronograph', array['Tiger', 'Tiger Prince Date'], 2),
  ('tudor-hydronaut', 'Tudor', 'Hydronaut', '{}', 1),
  ('tudor-monarch', 'Tudor', 'Monarch', '{}', 1),
  ('seiko-prospex', 'Seiko', 'Prospex', '{}', 0),
  ('seiko-presage', 'Seiko', 'Presage', '{}', 0),
  ('seiko-seiko-5', 'Seiko', 'Seiko 5', '{}', 0),
  ('seiko-5-sports', 'Seiko', '5 Sports', array['5KX'], 1),
  ('seiko-skx', 'Seiko', 'SKX', array['SKX007', 'SKX009', 'SKX011', 'SKX013', 'SKX173'], 1),
  ('seiko-turtle', 'Seiko', 'Turtle', array['King Turtle'], 2),
  ('seiko-samurai', 'Seiko', 'Samurai', array['King Samurai'], 2),
  ('seiko-sumo', 'Seiko', 'Sumo', '{}', 2),
  ('seiko-monster', 'Seiko', 'Monster', array['Black Monster', 'Orange Monster'], 2),
  ('seiko-tuna', 'Seiko', 'Tuna', array['Tuna Can', 'Darth Tuna', 'Emperor Tuna'], 2),
  ('seiko-marinemaster', 'Seiko', 'Marinemaster', array['MM300'], 2),
  ('seiko-captain-willard', 'Seiko', 'Captain Willard', array['Willard'], 2),
  ('seiko-arnie', 'Seiko', 'Arnie', '{}', 2),
  ('seiko-shogun', 'Seiko', 'Shogun', '{}', 2),
  ('seiko-62mas', 'Seiko', '62MAS', '{}', 2),
  ('seiko-alpinist', 'Seiko', 'Alpinist', array['SARB017'], 2),
  ('seiko-landmaster', 'Seiko', 'Landmaster', '{}', 2),
  ('seiko-speedtimer', 'Seiko', 'Speedtimer', '{}', 2),
  ('seiko-6138-chronograph', 'Seiko', '6138 Chronograph', array['6138', 'Bullhead', 'Kakume', 'UFO'], 1),
  ('seiko-6139-chronograph', 'Seiko', '6139 Chronograph', array['6139', 'Pogue'], 1),
  ('seiko-cocktail-time', 'Seiko', 'Cocktail Time', array['Presage Cocktail Time'], 2),
  ('seiko-sharp-edged', 'Seiko', 'Sharp Edged', array['Presage Sharp Edged'], 2),
  ('seiko-king-seiko', 'Seiko', 'King Seiko', '{}', 1),
  ('seiko-lord-matic', 'Seiko', 'Lord Matic', '{}', 1),
  ('seiko-bell-matic', 'Seiko', 'Bell-Matic', '{}', 1),
  ('seiko-astron', 'Seiko', 'Astron', '{}', 1),
  ('seiko-sportura', 'Seiko', 'Sportura', '{}', 1),
  ('seiko-premier', 'Seiko', 'Premier', '{}', 1),
  ('seiko-coutura', 'Seiko', 'Coutura', '{}', 1),
  ('seiko-recraft', 'Seiko', 'Recraft', '{}', 1),
  ('seiko-sarb', 'Seiko', 'SARB', array['SARB033', 'SARB035'], 1),
  ('seiko-selection', 'Seiko', 'Selection', array['Seiko Selection'], 1),
  ('grand-seiko-heritage', 'Grand Seiko', 'Heritage', '{}', 0),
  ('grand-seiko-elegance', 'Grand Seiko', 'Elegance', '{}', 0),
  ('grand-seiko-sport', 'Grand Seiko', 'Sport', '{}', 0),
  ('grand-seiko-masterpiece', 'Grand Seiko', 'Masterpiece', '{}', 0),
  ('grand-seiko-spring-drive', 'Grand Seiko', 'Spring Drive', '{}', 0),
  ('grand-seiko-hi-beat-36000', 'Grand Seiko', 'Hi-Beat 36000', array['Hi-Beat', 'High-Beat'], 0),
  ('grand-seiko-mechanical', 'Grand Seiko', 'Mechanical', '{}', 0),
  ('grand-seiko-quartz', 'Grand Seiko', 'Quartz', array['9F Quartz'], 0),
  ('grand-seiko-evolution-9', 'Grand Seiko', 'Evolution 9', '{}', 1),
  ('grand-seiko-snowflake', 'Grand Seiko', 'Snowflake', '{}', 2),
  ('grand-seiko-skyflake', 'Grand Seiko', 'Skyflake', '{}', 2),
  ('grand-seiko-white-birch', 'Grand Seiko', 'White Birch', '{}', 2),
  ('grand-seiko-omiwatari', 'Grand Seiko', 'Omiwatari', '{}', 2),
  ('grand-seiko-shunbun', 'Grand Seiko', 'Shunbun', '{}', 2),
  ('grand-seiko-mount-iwate', 'Grand Seiko', 'Mount Iwate', array['Mt. Iwate'], 2),
  ('grand-seiko-tokyo-lion', 'Grand Seiko', 'Tokyo Lion', '{}', 2),
  ('grand-seiko-kodo', 'Grand Seiko', 'Kodo', '{}', 2),
  ('grand-seiko-44gs', 'Grand Seiko', '44GS', '{}', 1),
  ('grand-seiko-62gs', 'Grand Seiko', '62GS', '{}', 1),
  ('grand-seiko-45gs', 'Grand Seiko', '45GS', '{}', 1),
  ('cartier-tank', 'Cartier', 'Tank', '{}', 0),
  ('cartier-tank-must', 'Cartier', 'Tank Must', array['Must de Cartier', 'Must Tank', 'Tank Must de Cartier'], 2),
  ('cartier-tank-louis-cartier', 'Cartier', 'Tank Louis Cartier', array['Tank Louis'], 2),
  ('cartier-tank-francaise', 'Cartier', 'Tank Française', '{}', 2),
  ('cartier-tank-americaine', 'Cartier', 'Tank Américaine', '{}', 2),
  ('cartier-tank-anglaise', 'Cartier', 'Tank Anglaise', '{}', 2),
  ('cartier-tank-solo', 'Cartier', 'Tank Solo', '{}', 2),
  ('cartier-tank-normale', 'Cartier', 'Tank Normale', '{}', 2),
  ('cartier-tank-cintree', 'Cartier', 'Tank Cintrée', '{}', 2),
  ('cartier-tank-chinoise', 'Cartier', 'Tank Chinoise', '{}', 2),
  ('cartier-tank-mc', 'Cartier', 'Tank MC', '{}', 2),
  ('cartier-tank-asymetrique', 'Cartier', 'Tank Asymétrique', '{}', 2),
  ('cartier-tank-basculante', 'Cartier', 'Tank Basculante', '{}', 2),
  ('cartier-tank-divan', 'Cartier', 'Tank Divan', '{}', 2),
  ('cartier-santos', 'Cartier', 'Santos', array['Santos de Cartier'], 1),
  ('cartier-santos-dumont', 'Cartier', 'Santos-Dumont', '{}', 2),
  ('cartier-santos-100', 'Cartier', 'Santos 100', '{}', 2),
  ('cartier-santos-galbee', 'Cartier', 'Santos Galbée', '{}', 2),
  ('cartier-ballon-bleu', 'Cartier', 'Ballon Bleu', array['Ballon Bleu de Cartier', 'Ballon Blue', 'Ballon Blue de Cartier'], 1),
  ('cartier-panthere', 'Cartier', 'Panthère', array['Panthère de Cartier'], 1),
  ('cartier-pasha', 'Cartier', 'Pasha', array['Pasha de Cartier'], 1),
  ('cartier-calibre-de-cartier', 'Cartier', 'Calibre de Cartier', '{}', 1),
  ('cartier-ronde', 'Cartier', 'Ronde', array['Ronde de Cartier', 'Ronde Solo', 'Ronde Must', 'Ronde Louis Cartier'], 1),
  ('cartier-rotonde', 'Cartier', 'Rotonde', array['Rotonde de Cartier'], 1),
  ('cartier-cle', 'Cartier', 'Clé', array['Clé de Cartier'], 1),
  ('cartier-drive', 'Cartier', 'Drive', array['Drive de Cartier'], 1),
  ('cartier-tortue', 'Cartier', 'Tortue', '{}', 1),
  ('cartier-crash', 'Cartier', 'Crash', array['Crash de Cartier'], 1),
  ('cartier-baignoire', 'Cartier', 'Baignoire', '{}', 1),
  ('cartier-cloche', 'Cartier', 'Cloche', array['Cloche de Cartier'], 1),
  ('cartier-tonneau', 'Cartier', 'Tonneau', '{}', 1),
  ('cartier-roadster', 'Cartier', 'Roadster', '{}', 1),
  ('cartier-must-21', 'Cartier', 'Must 21', array['21 Must de Cartier'], 1),
  ('cartier-cougar', 'Cartier', 'Cougar', '{}', 1),
  ('patek-philippe-complications', 'Patek Philippe', 'Complications', '{}', 0),
  ('patek-philippe-grand-complications', 'Patek Philippe', 'Grand Complications', '{}', 0),
  ('patek-philippe-annual-calendar', 'Patek Philippe', 'Annual Calendar', '{}', 0),
  ('patek-philippe-perpetual-calendar', 'Patek Philippe', 'Perpetual Calendar', '{}', 0),
  ('patek-philippe-perpetual-calendar-chronograph', 'Patek Philippe', 'Perpetual Calendar Chronograph', '{}', 0),
  ('patek-philippe-world-time', 'Patek Philippe', 'World Time', '{}', 0),
  ('patek-philippe-travel-time', 'Patek Philippe', 'Travel Time', '{}', 0),
  ('patek-philippe-minute-repeater', 'Patek Philippe', 'Minute Repeater', '{}', 0),
  ('patek-philippe-nautilus', 'Patek Philippe', 'Nautilus', '{}', 1),
  ('patek-philippe-aquanaut', 'Patek Philippe', 'Aquanaut', array['Aquanaut Luce'], 1),
  ('patek-philippe-calatrava', 'Patek Philippe', 'Calatrava', '{}', 1),
  ('patek-philippe-calatrava-pilot-travel-time', 'Patek Philippe', 'Calatrava Pilot Travel Time', array['Pilot Travel Time'], 2),
  ('patek-philippe-cubitus', 'Patek Philippe', 'Cubitus', '{}', 1),
  ('patek-philippe-golden-ellipse', 'Patek Philippe', 'Golden Ellipse', array['Ellipse'], 1),
  ('patek-philippe-gondolo', 'Patek Philippe', 'Gondolo', '{}', 1),
  ('patek-philippe-twenty-4', 'Patek Philippe', 'Twenty~4', array['Twenty-Four'], 1),
  ('patek-philippe-weekly-calendar', 'Patek Philippe', 'Weekly Calendar', array['Calatrava Weekly Calendar'], 1),
  ('patek-philippe-celestial', 'Patek Philippe', 'Celestial', '{}', 2),
  ('patek-philippe-sky-moon-tourbillon', 'Patek Philippe', 'Sky Moon Tourbillon', '{}', 2),
  ('patek-philippe-grandmaster-chime', 'Patek Philippe', 'Grandmaster Chime', '{}', 2),
  ('audemars-piguet-royal-oak', 'Audemars Piguet', 'Royal Oak', '{}', 1),
  ('audemars-piguet-royal-oak-offshore', 'Audemars Piguet', 'Royal Oak Offshore', array['Offshore'], 2),
  ('audemars-piguet-royal-oak-concept', 'Audemars Piguet', 'Royal Oak Concept', '{}', 2),
  ('audemars-piguet-code-11-59', 'Audemars Piguet', 'Code 11.59', array['Code 11.59 by Audemars Piguet'], 1),
  ('audemars-piguet-millenary', 'Audemars Piguet', 'Millenary', '{}', 1),
  ('audemars-piguet-jules-audemars', 'Audemars Piguet', 'Jules Audemars', '{}', 1),
  ('audemars-piguet-edward-piguet', 'Audemars Piguet', 'Edward Piguet', '{}', 1),
  ('audemars-piguet-re-master', 'Audemars Piguet', '[Re]Master', array['Remaster01', 'Remaster02'], 1),
  ('audemars-piguet-neo-frame', 'Audemars Piguet', 'Neo Frame', '{}', 1),
  ('audemars-piguet-star-wheel', 'Audemars Piguet', 'Star Wheel', '{}', 2),
  ('jaeger-lecoultre-master', 'Jaeger-LeCoultre', 'Master', '{}', 0),
  ('jaeger-lecoultre-reverso', 'Jaeger-LeCoultre', 'Reverso', array['Grande Reverso'], 1),
  ('jaeger-lecoultre-master-control', 'Jaeger-LeCoultre', 'Master Control', '{}', 1),
  ('jaeger-lecoultre-master-ultra-thin', 'Jaeger-LeCoultre', 'Master Ultra Thin', '{}', 1),
  ('jaeger-lecoultre-master-grande-tradition', 'Jaeger-LeCoultre', 'Master Grande Tradition', '{}', 1),
  ('jaeger-lecoultre-master-compressor', 'Jaeger-LeCoultre', 'Master Compressor', array['Master Extreme'], 1),
  ('jaeger-lecoultre-polaris', 'Jaeger-LeCoultre', 'Polaris', '{}', 2),
  ('jaeger-lecoultre-memovox', 'Jaeger-LeCoultre', 'Memovox', array['Master Memovox'], 1),
  ('jaeger-lecoultre-rendez-vous', 'Jaeger-LeCoultre', 'Rendez-Vous', '{}', 1),
  ('jaeger-lecoultre-duometre', 'Jaeger-LeCoultre', 'Duomètre', '{}', 1),
  ('jaeger-lecoultre-geophysic', 'Jaeger-LeCoultre', 'Geophysic', '{}', 1),
  ('jaeger-lecoultre-futurematic', 'Jaeger-LeCoultre', 'Futurematic', '{}', 1),
  ('jaeger-lecoultre-amvox', 'Jaeger-LeCoultre', 'AMVOX', '{}', 1),
  ('jaeger-lecoultre-deep-sea', 'Jaeger-LeCoultre', 'Deep Sea', array['Deep Sea Chronograph', 'Deep Sea Alarm'], 2),
  ('jaeger-lecoultre-calibre-101', 'Jaeger-LeCoultre', 'Calibre 101', '{}', 1),
  ('iwc-portugieser', 'IWC', 'Portugieser', array['Portuguese'], 0),
  ('iwc-portugieser-chronograph', 'IWC', 'Portugieser Chronograph', array['Portuguese Chronograph', 'Portugieser Chrono-Automatic', 'Portuguese Chrono-Automatic'], 1),
  ('iwc-portugieser-yacht-club', 'IWC', 'Portugieser Yacht Club', array['Portuguese Yacht Club', 'Yacht Club'], 2),
  ('iwc-pilots-watch', 'IWC', 'Pilot''s Watch', array['Pilot', 'Pilot''s', 'Fliegeruhr'], 0),
  ('iwc-pilots-watch-chronograph', 'IWC', 'Pilot''s Watch Chronograph', array['Pilot Chronograph', 'Pilot''s Chronograph', 'Fliegerchronograph'], 1),
  ('iwc-pilots-watch-mark', 'IWC', 'Pilot''s Watch Mark', array['Mark XI', 'Mark XII', 'Mark XV', 'Mark XVI', 'Mark XVII', 'Mark XVIII', 'Mark XX', 'Pilot''s Watch Mark XVIII', 'Pilot''s Watch Mark XX'], 2),
  ('iwc-pilots-watch-spitfire', 'IWC', 'Pilot''s Watch Spitfire', array['Spitfire', 'Pilot''s Watch Chronograph Spitfire'], 2),
  ('iwc-big-pilot', 'IWC', 'Big Pilot', array['Big Pilot''s Watch'], 2),
  ('iwc-ingenieur', 'IWC', 'Ingenieur', '{}', 1),
  ('iwc-aquatimer', 'IWC', 'Aquatimer', array['GST Aquatimer'], 1),
  ('iwc-portofino', 'IWC', 'Portofino', '{}', 1),
  ('iwc-da-vinci', 'IWC', 'Da Vinci', '{}', 1),
  ('iwc-gst', 'IWC', 'GST', array['GST Chronograph'], 1),
  ('iwc-pallweber', 'IWC', 'Pallweber', '{}', 1),
  ('breitling-bentley', 'Breitling', 'Bentley', array['Breitling for Bentley'], 0),
  ('breitling-navitimer', 'Breitling', 'Navitimer', array['Old Navitimer'], 1),
  ('breitling-navitimer-cosmonaute', 'Breitling', 'Navitimer Cosmonaute', array['Cosmonaute'], 2),
  ('breitling-superocean', 'Breitling', 'Superocean', array['Superocean Steelfish', 'Steelfish'], 1),
  ('breitling-superocean-heritage', 'Breitling', 'Superocean Heritage', '{}', 2),
  ('breitling-chronomat', 'Breitling', 'Chronomat', '{}', 1),
  ('breitling-shark', 'Breitling', 'Shark', array['Chrono Shark'], 1),
  ('breitling-avenger', 'Breitling', 'Avenger', array['Super Avenger'], 1),
  ('breitling-colt', 'Breitling', 'Colt', '{}', 1),
  ('breitling-premier', 'Breitling', 'Premier', '{}', 1),
  ('breitling-top-time', 'Breitling', 'Top Time', '{}', 1),
  ('breitling-endurance-pro', 'Breitling', 'Endurance Pro', '{}', 1),
  ('breitling-transocean', 'Breitling', 'Transocean', '{}', 1),
  ('breitling-galactic', 'Breitling', 'Galactic', '{}', 1),
  ('breitling-emergency', 'Breitling', 'Emergency', '{}', 1),
  ('breitling-aerospace', 'Breitling', 'Aerospace', '{}', 1),
  ('breitling-exospace', 'Breitling', 'Exospace', '{}', 1),
  ('breitling-montbrillant', 'Breitling', 'Montbrillant', '{}', 1),
  ('breitling-crosswind', 'Breitling', 'Crosswind', '{}', 2),
  ('breitling-cockpit', 'Breitling', 'Cockpit', array['Chrono Cockpit'], 1),
  ('breitling-blackbird', 'Breitling', 'Blackbird', '{}', 1),
  ('breitling-chrono-matic', 'Breitling', 'Chrono-Matic', '{}', 1),
  ('breitling-callistino', 'Breitling', 'Callistino', '{}', 1),
  ('breitling-chronoliner', 'Breitling', 'Chronoliner', '{}', 1),
  ('breitling-avi', 'Breitling', 'AVI', array['Classic AVI', 'Co-Pilot'], 2),
  ('tag-heuer-professional', 'TAG Heuer', 'Professional', '{}', 0),
  ('tag-heuer-carrera', 'TAG Heuer', 'Carrera', '{}', 1),
  ('tag-heuer-grand-carrera', 'TAG Heuer', 'Grand Carrera', '{}', 2),
  ('tag-heuer-connected', 'TAG Heuer', 'Connected', array['Carrera Connected'], 2),
  ('tag-heuer-monaco', 'TAG Heuer', 'Monaco', '{}', 1),
  ('tag-heuer-aquaracer', 'TAG Heuer', 'Aquaracer', '{}', 1),
  ('tag-heuer-formula-1', 'TAG Heuer', 'Formula 1', array['Formula One', 'F1'], 1),
  ('tag-heuer-link', 'TAG Heuer', 'Link', '{}', 1),
  ('tag-heuer-autavia', 'TAG Heuer', 'Autavia', '{}', 1),
  ('tag-heuer-monza', 'TAG Heuer', 'Monza', '{}', 1),
  ('tag-heuer-s-el', 'TAG Heuer', 'S/el', array['Sports Elegance'], 1),
  ('tag-heuer-kirium', 'TAG Heuer', 'Kirium', '{}', 1),
  ('tag-heuer-1000', 'TAG Heuer', '1000', array['1000 Series'], 1),
  ('tag-heuer-2000', 'TAG Heuer', '2000', array['2000 Series', '2000 Exclusive', '2000 Professional', 'Professional 2000'], 1),
  ('tag-heuer-4000', 'TAG Heuer', '4000', array['4000 Series'], 1),
  ('tag-heuer-6000', 'TAG Heuer', '6000', array['6000 Series'], 1),
  ('tag-heuer-silverstone', 'TAG Heuer', 'Silverstone', '{}', 1),
  ('tag-heuer-camaro', 'TAG Heuer', 'Camaro', '{}', 1),
  ('tag-heuer-skipper', 'TAG Heuer', 'Skipper', '{}', 2),
  ('tag-heuer-targa-florio', 'TAG Heuer', 'Targa Florio', '{}', 1),
  ('tag-heuer-alter-ego', 'TAG Heuer', 'Alter Ego', '{}', 1),
  ('tag-heuer-slr', 'TAG Heuer', 'SLR', '{}', 2),
  ('tissot-heritage', 'Tissot', 'Heritage', '{}', 0),
  ('tissot-t-classic', 'Tissot', 'T-Classic', '{}', 0),
  ('tissot-t-sport', 'Tissot', 'T-Sport', '{}', 0),
  ('tissot-t-lady', 'Tissot', 'T-Lady', '{}', 0),
  ('tissot-prx', 'Tissot', 'PRX', '{}', 1),
  ('tissot-seastar', 'Tissot', 'Seastar', '{}', 1),
  ('tissot-le-locle', 'Tissot', 'Le Locle', '{}', 1),
  ('tissot-gentleman', 'Tissot', 'Gentleman', '{}', 1),
  ('tissot-visodate', 'Tissot', 'Visodate', array['Heritage Visodate'], 1),
  ('tissot-t-touch', 'Tissot', 'T-Touch', '{}', 1),
  ('tissot-t-race', 'Tissot', 'T-Race', '{}', 1),
  ('tissot-prs-516', 'Tissot', 'PRS 516', '{}', 1),
  ('tissot-pr-516', 'Tissot', 'PR 516', '{}', 1),
  ('tissot-prc-200', 'Tissot', 'PRC 200', '{}', 1),
  ('tissot-prc-100', 'Tissot', 'PRC 100', '{}', 1),
  ('tissot-prs-200', 'Tissot', 'PRS 200', '{}', 1),
  ('tissot-pr-100', 'Tissot', 'PR 100', '{}', 1),
  ('tissot-pr-50', 'Tissot', 'PR 50', '{}', 1),
  ('tissot-everytime', 'Tissot', 'Everytime', '{}', 1),
  ('tissot-tradition', 'Tissot', 'Tradition', '{}', 1),
  ('tissot-chemin-des-tourelles', 'Tissot', 'Chemin des Tourelles', '{}', 1),
  ('tissot-couturier', 'Tissot', 'Couturier', '{}', 1),
  ('tissot-supersport', 'Tissot', 'Supersport', '{}', 1),
  ('tissot-chrono-xl', 'Tissot', 'Chrono XL', '{}', 1),
  ('tissot-ballade', 'Tissot', 'Ballade', '{}', 1),
  ('tissot-carson', 'Tissot', 'Carson', '{}', 1),
  ('tissot-luxury', 'Tissot', 'Luxury', '{}', 1),
  ('tissot-v8', 'Tissot', 'V8', '{}', 1),
  ('tissot-bellissima', 'Tissot', 'Bellissima', '{}', 1),
  ('tissot-lovely', 'Tissot', 'Lovely', '{}', 1),
  ('tissot-flamingo', 'Tissot', 'Flamingo', '{}', 1),
  ('tissot-quickster', 'Tissot', 'Quickster', '{}', 1),
  ('tissot-sideral', 'Tissot', 'Sideral', '{}', 1),
  ('tissot-classic-dream', 'Tissot', 'Classic Dream', '{}', 1),
  ('tissot-bridgeport', 'Tissot', 'Bridgeport', '{}', 1),
  ('tissot-stylist', 'Tissot', 'Stylist', '{}', 1),
  ('hamilton-khaki', 'Hamilton', 'Khaki', '{}', 0),
  ('hamilton-american-classic', 'Hamilton', 'American Classic', '{}', 0),
  ('hamilton-khaki-field', 'Hamilton', 'Khaki Field', '{}', 1),
  ('hamilton-khaki-field-mechanical', 'Hamilton', 'Khaki Field Mechanical', array['Khaki Mechanical'], 2),
  ('hamilton-khaki-field-murph', 'Hamilton', 'Khaki Field Murph', array['Murph'], 2),
  ('hamilton-khaki-field-king', 'Hamilton', 'Khaki Field King', array['Khaki King'], 2),
  ('hamilton-khaki-field-expedition', 'Hamilton', 'Khaki Field Expedition', '{}', 2),
  ('hamilton-khaki-aviation', 'Hamilton', 'Khaki Aviation', array['Khaki Pilot'], 1),
  ('hamilton-khaki-x-wind', 'Hamilton', 'Khaki X-Wind', array['X-Wind', 'Khaki Aviation X-Wind'], 2),
  ('hamilton-khaki-aviation-converter', 'Hamilton', 'Khaki Aviation Converter', '{}', 2),
  ('hamilton-khaki-navy', 'Hamilton', 'Khaki Navy', '{}', 1),
  ('hamilton-khaki-navy-scuba', 'Hamilton', 'Khaki Navy Scuba', array['Khaki Scuba'], 2),
  ('hamilton-khaki-navy-frogman', 'Hamilton', 'Khaki Navy Frogman', array['Frogman'], 2),
  ('hamilton-khaki-navy-belowzero', 'Hamilton', 'Khaki Navy BeLOWZERO', array['BeLOWZERO'], 2),
  ('hamilton-jazzmaster', 'Hamilton', 'Jazzmaster', '{}', 1),
  ('hamilton-ventura', 'Hamilton', 'Ventura', '{}', 1),
  ('hamilton-intra-matic', 'Hamilton', 'Intra-Matic', '{}', 1),
  ('hamilton-pan-europ', 'Hamilton', 'Pan Europ', '{}', 1),
  ('hamilton-boulton', 'Hamilton', 'Boulton', '{}', 1),
  ('hamilton-ardmore', 'Hamilton', 'Ardmore', '{}', 1),
  ('hamilton-broadway', 'Hamilton', 'Broadway', '{}', 1),
  ('hamilton-railroad', 'Hamilton', 'Railroad', '{}', 1),
  ('hamilton-psr', 'Hamilton', 'PSR', '{}', 1),
  ('hamilton-chrono-matic', 'Hamilton', 'Chrono-Matic', '{}', 1),
  ('hamilton-valiant', 'Hamilton', 'Valiant', '{}', 1),
  ('hamilton-spirit-of-liberty', 'Hamilton', 'Spirit of Liberty', '{}', 1),
  ('hamilton-lady-hamilton', 'Hamilton', 'Lady Hamilton', '{}', 1),
  ('hamilton-thin-o-matic', 'Hamilton', 'Thin-O-Matic', '{}', 1),
  ('longines-heritage', 'Longines', 'Heritage', '{}', 0),
  ('longines-hydroconquest', 'Longines', 'HydroConquest', '{}', 1),
  ('longines-conquest', 'Longines', 'Conquest', '{}', 1),
  ('longines-conquest-classic', 'Longines', 'Conquest Classic', '{}', 2),
  ('longines-conquest-heritage', 'Longines', 'Conquest Heritage', '{}', 2),
  ('longines-conquest-v-h-p', 'Longines', 'Conquest V.H.P.', array['V.H.P.'], 2),
  ('longines-master-collection', 'Longines', 'Master Collection', '{}', 1),
  ('longines-spirit', 'Longines', 'Spirit', '{}', 1),
  ('longines-spirit-zulu-time', 'Longines', 'Spirit Zulu Time', array['Zulu Time'], 2),
  ('longines-spirit-flyback', 'Longines', 'Spirit Flyback', '{}', 2),
  ('longines-legend-diver', 'Longines', 'Legend Diver', array['Heritage Legend Diver'], 1),
  ('longines-skin-diver', 'Longines', 'Skin Diver', array['Heritage Skin Diver'], 1),
  ('longines-heritage-classic', 'Longines', 'Heritage Classic', '{}', 1),
  ('longines-heritage-military', 'Longines', 'Heritage Military', '{}', 1),
  ('longines-dolcevita', 'Longines', 'DolceVita', '{}', 1),
  ('longines-mini-dolcevita', 'Longines', 'Mini DolceVita', '{}', 2),
  ('longines-la-grande-classique', 'Longines', 'La Grande Classique', '{}', 1),
  ('longines-presence', 'Longines', 'Présence', '{}', 1),
  ('longines-flagship', 'Longines', 'Flagship', '{}', 1),
  ('longines-flagship-heritage', 'Longines', 'Flagship Heritage', '{}', 2),
  ('longines-primaluna', 'Longines', 'PrimaLuna', '{}', 1),
  ('longines-evidenza', 'Longines', 'Evidenza', '{}', 1),
  ('longines-record', 'Longines', 'Record', '{}', 1),
  ('longines-elegant', 'Longines', 'Elegant', array['Elegant Collection'], 1),
  ('longines-saint-imier', 'Longines', 'Saint-Imier', '{}', 1),
  ('longines-avigation', 'Longines', 'Avigation', array['BigEye', 'Avigation BigEye'], 1),
  ('longines-lindbergh', 'Longines', 'Lindbergh', array['Lindbergh Hour Angle', 'Hour Angle Watch'], 1),
  ('longines-ultra-chron', 'Longines', 'Ultra-Chron', '{}', 1),
  ('longines-symphonette', 'Longines', 'Symphonette', '{}', 1),
  ('longines-admiral', 'Longines', 'Admiral', '{}', 1),
  ('longines-lyre', 'Longines', 'Lyre', '{}', 1),
  ('longines-pilot-majetek', 'Longines', 'Pilot Majetek', array['Majetek'], 1),
  ('longines-1832', 'Longines', '1832', '{}', 1),
  ('longines-grandevitesse', 'Longines', 'GrandeVitesse', '{}', 1),
  ('longines-equestrian', 'Longines', 'Equestrian', '{}', 1),
  ('casio-g-shock', 'Casio', 'G-Shock', '{}', 0),
  ('casio-vintage', 'Casio', 'Vintage', '{}', 0),
  ('casio-g-shock-ga-2100', 'Casio', 'G-Shock GA-2100', array['CasiOak', 'GA-2100', 'GA-B2100'], 2),
  ('casio-g-shock-gm-2100', 'Casio', 'G-Shock GM-2100', array['GM-2100', 'GM-B2100'], 2),
  ('casio-g-shock-riseman', 'Casio', 'G-Shock Riseman', array['Riseman', 'GW-9200'], 2),
  ('casio-g-shock-ga-100', 'Casio', 'G-Shock GA-100', array['GA-100'], 2),
  ('casio-g-shock-ga-110', 'Casio', 'G-Shock GA-110', array['GA-110'], 2),
  ('casio-g-shock-ga-700', 'Casio', 'G-Shock GA-700', array['GA-700'], 2),
  ('casio-g-shock-5600', 'Casio', 'G-Shock 5600', array['DW-5600', 'DW-5600E', 'GW-M5610', 'GW-M5610U', 'GWX-5600'], 2),
  ('casio-g-shock-5000', 'Casio', 'G-Shock 5000', array['DW-5000', 'DW-5000C', 'GW-5000', 'GW-5000U'], 2),
  ('casio-g-shock-full-metal', 'Casio', 'G-Shock Full Metal', array['GMW-B5000', 'Full Metal Square'], 2),
  ('casio-g-shock-6900', 'Casio', 'G-Shock 6900', array['DW-6900', 'GW-6900'], 2),
  ('casio-g-shock-frogman', 'Casio', 'G-Shock Frogman', array['Frogman', 'GWF-1000', 'GWF-D1000', 'DW-8200'], 2),
  ('casio-g-shock-rangeman', 'Casio', 'G-Shock Rangeman', array['Rangeman', 'GW-9400', 'GPR-B1000'], 2),
  ('casio-g-shock-mudmaster', 'Casio', 'G-Shock Mudmaster', array['Mudmaster', 'GWG-1000', 'GWG-2000', 'GG-1000', 'GG-B100'], 2),
  ('casio-g-shock-mudman', 'Casio', 'G-Shock Mudman', array['Mudman', 'G-9000', 'GW-9300', 'GW-9500'], 2),
  ('casio-g-shock-gulfmaster', 'Casio', 'G-Shock Gulfmaster', array['Gulfmaster', 'GWN-Q1000'], 2),
  ('casio-g-shock-gravitymaster', 'Casio', 'G-Shock Gravitymaster', array['Gravitymaster'], 2),
  ('casio-g-shock-mr-g', 'Casio', 'G-Shock MR-G', array['MR-G'], 2),
  ('casio-g-shock-mt-g', 'Casio', 'G-Shock MT-G', array['MT-G'], 2),
  ('casio-g-shock-g-steel', 'Casio', 'G-Shock G-Steel', array['G-Steel'], 2),
  ('casio-baby-g', 'Casio', 'Baby-G', '{}', 1),
  ('casio-mdv-106', 'Casio', 'MDV-106', array['Duro', 'Marlin', 'Duro Marlin'], 1),
  ('casio-f-91w', 'Casio', 'F-91W', array['F-91'], 1),
  ('casio-a158w', 'Casio', 'A158W', array['A158'], 1),
  ('casio-a168w', 'Casio', 'A168W', array['A168'], 1),
  ('casio-ae-1200wh', 'Casio', 'AE-1200WH', array['AE-1200', 'Casio Royale'], 1),
  ('casio-ca-53w', 'Casio', 'CA-53W', array['CA-53'], 1),
  ('casio-databank', 'Casio', 'Databank', '{}', 1),
  ('casio-edifice', 'Casio', 'Edifice', '{}', 1),
  ('casio-pro-trek', 'Casio', 'Pro Trek', '{}', 1),
  ('casio-oceanus', 'Casio', 'Oceanus', '{}', 1),
  ('casio-lineage', 'Casio', 'Lineage', '{}', 1),
  ('casio-wave-ceptor', 'Casio', 'Wave Ceptor', '{}', 1),
  ('casio-sgw-300', 'Casio', 'SGW-300', array['SGW-300H'], 1),
  ('casio-sgw-400', 'Casio', 'SGW-400', array['SGW-400H', 'SGW-400HD'], 1),
  ('casio-mq-24', 'Casio', 'MQ-24', '{}', 1),
  ('casio-aq-230', 'Casio', 'AQ-230', '{}', 1),
  ('casio-aq-800', 'Casio', 'AQ-800', array['AQ-800E'], 1),
  ('panerai-luminor', 'Panerai', 'Luminor', '{}', 0),
  ('panerai-luminor-marina', 'Panerai', 'Luminor Marina', '{}', 1),
  ('panerai-luminor-base', 'Panerai', 'Luminor Base', array['Luminor Base Logo'], 1),
  ('panerai-luminor-due', 'Panerai', 'Luminor Due', '{}', 2),
  ('panerai-luminor-gmt', 'Panerai', 'Luminor GMT', '{}', 1),
  ('panerai-luminor-chrono', 'Panerai', 'Luminor Chrono', '{}', 1),
  ('panerai-luminor-power-reserve', 'Panerai', 'Luminor Power Reserve', '{}', 1),
  ('panerai-luminor-1950', 'Panerai', 'Luminor 1950', '{}', 1),
  ('panerai-submersible', 'Panerai', 'Submersible', array['Luminor Submersible'], 2),
  ('panerai-radiomir', 'Panerai', 'Radiomir', '{}', 1),
  ('panerai-radiomir-1940', 'Panerai', 'Radiomir 1940', '{}', 2),
  ('panerai-radiomir-black-seal', 'Panerai', 'Radiomir Black Seal', array['Black Seal'], 2),
  ('panerai-radiomir-california', 'Panerai', 'Radiomir California', '{}', 2),
  ('panerai-mare-nostrum', 'Panerai', 'Mare Nostrum', '{}', 1),
  ('citizen-eco-drive', 'Citizen', 'Eco-Drive', '{}', 0),
  ('citizen-promaster', 'Citizen', 'Promaster', '{}', 0),
  ('citizen-promaster-dive', 'Citizen', 'Promaster Dive', array['Promaster Diver', 'Promaster Marine'], 1),
  ('citizen-aqualand', 'Citizen', 'Aqualand', array['Promaster Aqualand', 'Aqualand Duplex'], 2),
  ('citizen-skyhawk', 'Citizen', 'Skyhawk', array['Promaster Skyhawk', 'Skyhawk A-T'], 2),
  ('citizen-navihawk', 'Citizen', 'Navihawk', array['Promaster Navihawk', 'Navihawk A-T'], 2),
  ('citizen-nighthawk', 'Citizen', 'Nighthawk', array['Promaster Nighthawk'], 2),
  ('citizen-blue-angels', 'Citizen', 'Blue Angels', '{}', 2),
  ('citizen-fugu', 'Citizen', 'Fugu', array['Promaster Fugu'], 2),
  ('citizen-attesa', 'Citizen', 'Attesa', '{}', 1),
  ('citizen-exceed', 'Citizen', 'Exceed', '{}', 1),
  ('citizen-series-8', 'Citizen', 'Series 8', '{}', 1),
  ('citizen-the-citizen', 'Citizen', 'The Citizen', array['Chronomaster'], 1),
  ('citizen-tsuyosa', 'Citizen', 'Tsuyosa', '{}', 1),
  ('citizen-satellite-wave', 'Citizen', 'Satellite Wave', '{}', 1),
  ('citizen-world-chronograph-a-t', 'Citizen', 'World Chronograph A-T', array['World Chronograph', 'World Chronotime'], 1),
  ('citizen-chandler', 'Citizen', 'Chandler', '{}', 1),
  ('citizen-garrison', 'Citizen', 'Garrison', '{}', 1),
  ('citizen-corso', 'Citizen', 'Corso', '{}', 1),
  ('citizen-brycen', 'Citizen', 'Brycen', '{}', 1),
  ('citizen-axiom', 'Citizen', 'Axiom', '{}', 1),
  ('citizen-bullhead', 'Citizen', 'Bullhead', array['Challenge Timer'], 1),
  ('citizen-ana-digi-temp', 'Citizen', 'Ana-Digi Temp', '{}', 1),
  ('bulova-classic', 'Bulova', 'Classic', '{}', 0),
  ('bulova-lunar-pilot', 'Bulova', 'Lunar Pilot', array['Moon Watch'], 1),
  ('bulova-a-15-pilot', 'Bulova', 'A-15 Pilot', array['A-15'], 1),
  ('bulova-hack', 'Bulova', 'Hack', array['Hack Watch'], 1),
  ('bulova-accutron', 'Bulova', 'Accutron', array['Spaceview', 'Accutron Spaceview'], 1),
  ('bulova-precisionist', 'Bulova', 'Precisionist', '{}', 1),
  ('bulova-curv', 'Bulova', 'CURV', '{}', 1),
  ('bulova-oceanographer', 'Bulova', 'Oceanographer', array['Devil Diver', 'Oceanographer Devil Diver'], 1),
  ('bulova-mil-ships', 'Bulova', 'Mil Ships', '{}', 1),
  ('bulova-computron', 'Bulova', 'Computron', '{}', 1),
  ('bulova-marine-star', 'Bulova', 'Marine Star', '{}', 1),
  ('bulova-sutton', 'Bulova', 'Sutton', '{}', 1),
  ('bulova-jet-star', 'Bulova', 'Jet Star', '{}', 1),
  ('bulova-super-seville', 'Bulova', 'Super Seville', '{}', 1),
  ('bulova-parking-meter', 'Bulova', 'Parking Meter', '{}', 1),
  ('bulova-surveyor', 'Bulova', 'Surveyor', '{}', 1),
  ('orient-bambino', 'Orient', 'Bambino', '{}', 1),
  ('orient-kamasu', 'Orient', 'Kamasu', '{}', 1),
  ('orient-mako', 'Orient', 'Mako', '{}', 1),
  ('orient-ray', 'Orient', 'Ray', '{}', 1),
  ('orient-star', 'Orient', 'Star', '{}', 0),
  ('orient-triton', 'Orient', 'Triton', '{}', 1),
  ('orient-defender', 'Orient', 'Defender', '{}', 1),
  ('orient-sun-and-moon', 'Orient', 'Sun and Moon', '{}', 1),
  ('orient-neptune', 'Orient', 'Neptune', '{}', 1),
  ('oris-aquis', 'Oris', 'Aquis', array['Aquis Date'], 1),
  ('oris-divers-sixty-five', 'Oris', 'Divers Sixty-Five', array['Divers 65'], 1),
  ('oris-big-crown', 'Oris', 'Big Crown', '{}', 0),
  ('oris-big-crown-pointer-date', 'Oris', 'Big Crown Pointer Date', array['Pointer Date'], 1),
  ('oris-propilot', 'Oris', 'ProPilot', array['Big Crown ProPilot'], 1),
  ('oris-propilot-x', 'Oris', 'ProPilot X', '{}', 2),
  ('oris-artelier', 'Oris', 'Artelier', '{}', 1),
  ('oris-williams', 'Oris', 'Williams', '{}', 1),
  ('oris-tt1', 'Oris', 'TT1', '{}', 1),
  ('timex-weekender', 'Timex', 'Weekender', '{}', 1),
  ('timex-expedition', 'Timex', 'Expedition', array['Expedition Scout'], 1),
  ('timex-marlin', 'Timex', 'Marlin', '{}', 1),
  ('timex-q-timex', 'Timex', 'Q Timex', array['Q'], 1),
  ('timex-waterbury', 'Timex', 'Waterbury', '{}', 1),
  ('timex-easy-reader', 'Timex', 'Easy Reader', '{}', 1),
  ('timex-ironman', 'Timex', 'Ironman', '{}', 1),
  ('timex-m79', 'Timex', 'M79', '{}', 2),
  ('timex-giorgio-galli-s1', 'Timex', 'Giorgio Galli S1', '{}', 2),
  ('zenith-el-primero', 'Zenith', 'El Primero', '{}', 0),
  ('zenith-chronomaster', 'Zenith', 'Chronomaster', '{}', 0),
  ('zenith-chronomaster-sport', 'Zenith', 'Chronomaster Sport', '{}', 2),
  ('zenith-chronomaster-original', 'Zenith', 'Chronomaster Original', '{}', 2),
  ('zenith-chronomaster-open', 'Zenith', 'Chronomaster Open', '{}', 2),
  ('zenith-defy', 'Zenith', 'Defy', '{}', 1),
  ('zenith-pilot', 'Zenith', 'Pilot', array['Pilot Type 20'], 1),
  ('zenith-elite', 'Zenith', 'Elite', '{}', 1),
  ('zenith-captain', 'Zenith', 'Captain', '{}', 1),
  ('vacheron-constantin-overseas', 'Vacheron Constantin', 'Overseas', '{}', 1),
  ('vacheron-constantin-patrimony', 'Vacheron Constantin', 'Patrimony', '{}', 1),
  ('vacheron-constantin-traditionnelle', 'Vacheron Constantin', 'Traditionnelle', '{}', 1),
  ('vacheron-constantin-fiftysix', 'Vacheron Constantin', 'Fiftysix', '{}', 1),
  ('vacheron-constantin-historiques', 'Vacheron Constantin', 'Historiques', '{}', 0),
  ('vacheron-constantin-historiques-222', 'Vacheron Constantin', 'Historiques 222', array['222'], 2),
  ('vacheron-constantin-historiques-american-1921', 'Vacheron Constantin', 'Historiques American 1921', array['American 1921'], 2),
  ('vacheron-constantin-malte', 'Vacheron Constantin', 'Malte', '{}', 1),
  ('vacheron-constantin-quai-de-lile', 'Vacheron Constantin', 'Quai de l''Ile', '{}', 1),
  ('vacheron-constantin-metiers-dart', 'Vacheron Constantin', 'Métiers d''Art', '{}', 1),
  ('a-lange-sohne-lange-1', 'A. Lange & Söhne', 'Lange 1', '{}', 1),
  ('a-lange-sohne-saxonia', 'A. Lange & Söhne', 'Saxonia', '{}', 1),
  ('a-lange-sohne-datograph', 'A. Lange & Söhne', 'Datograph', '{}', 1),
  ('a-lange-sohne-zeitwerk', 'A. Lange & Söhne', 'Zeitwerk', '{}', 1),
  ('a-lange-sohne-odysseus', 'A. Lange & Söhne', 'Odysseus', '{}', 1),
  ('a-lange-sohne-1815', 'A. Lange & Söhne', '1815', '{}', 1),
  ('a-lange-sohne-richard-lange', 'A. Lange & Söhne', 'Richard Lange', '{}', 1),
  ('hublot-big-bang', 'Hublot', 'Big Bang', '{}', 1),
  ('hublot-classic-fusion', 'Hublot', 'Classic Fusion', '{}', 1),
  ('hublot-spirit-of-big-bang', 'Hublot', 'Spirit of Big Bang', '{}', 2),
  ('hublot-king-power', 'Hublot', 'King Power', '{}', 1),
  ('hublot-square-bang', 'Hublot', 'Square Bang', '{}', 2),
  ('bulgari-octo-finissimo', 'Bulgari', 'Octo Finissimo', '{}', 2),
  ('bulgari-octo-roma', 'Bulgari', 'Octo Roma', '{}', 2),
  ('bulgari-octo', 'Bulgari', 'Octo', '{}', 1),
  ('bulgari-serpenti', 'Bulgari', 'Serpenti', '{}', 1),
  ('bulgari-diagono', 'Bulgari', 'Diagono', '{}', 1),
  ('bulgari-bulgari-bulgari', 'Bulgari', 'Bulgari Bulgari', '{}', 1),
  ('blancpain-fifty-fathoms', 'Blancpain', 'Fifty Fathoms', '{}', 1),
  ('blancpain-fifty-fathoms-bathyscaphe', 'Blancpain', 'Fifty Fathoms Bathyscaphe', array['Bathyscaphe'], 2),
  ('blancpain-villeret', 'Blancpain', 'Villeret', '{}', 1),
  ('blancpain-leman', 'Blancpain', 'Léman', '{}', 1),
  ('breguet-classique', 'Breguet', 'Classique', '{}', 1),
  ('breguet-marine', 'Breguet', 'Marine', '{}', 1),
  ('breguet-type-xx', 'Breguet', 'Type XX', array['Type 20'], 1),
  ('breguet-type-xxi', 'Breguet', 'Type XXI', '{}', 1),
  ('breguet-tradition', 'Breguet', 'Tradition', '{}', 1),
  ('breguet-reine-de-naples', 'Breguet', 'Reine de Naples', '{}', 1),
  ('nomos-glashutte-tangente', 'Nomos Glashütte', 'Tangente', '{}', 1),
  ('nomos-glashutte-orion', 'Nomos Glashütte', 'Orion', '{}', 1),
  ('nomos-glashutte-metro', 'Nomos Glashütte', 'Metro', '{}', 1),
  ('nomos-glashutte-club', 'Nomos Glashütte', 'Club', '{}', 1),
  ('nomos-glashutte-club-campus', 'Nomos Glashütte', 'Club Campus', '{}', 2),
  ('nomos-glashutte-ahoi', 'Nomos Glashütte', 'Ahoi', '{}', 1),
  ('nomos-glashutte-ludwig', 'Nomos Glashütte', 'Ludwig', '{}', 1),
  ('nomos-glashutte-tetra', 'Nomos Glashütte', 'Tetra', '{}', 1),
  ('nomos-glashutte-zurich', 'Nomos Glashütte', 'Zürich', '{}', 1),
  ('nomos-glashutte-lambda', 'Nomos Glashütte', 'Lambda', '{}', 1),
  ('sinn-556', 'Sinn', '556', '{}', 1),
  ('sinn-104', 'Sinn', '104', '{}', 1),
  ('sinn-103', 'Sinn', '103', '{}', 1),
  ('sinn-356', 'Sinn', '356', '{}', 1),
  ('sinn-u1', 'Sinn', 'U1', '{}', 1),
  ('sinn-u50', 'Sinn', 'U50', '{}', 1),
  ('sinn-ezm-3', 'Sinn', 'EZM 3', '{}', 1),
  ('sinn-903', 'Sinn', '903', '{}', 1),
  ('sinn-144', 'Sinn', '144', '{}', 1),
  ('sinn-856', 'Sinn', '856', '{}', 1),
  ('sinn-857', 'Sinn', '857', '{}', 1),
  ('rado-captain-cook', 'Rado', 'Captain Cook', '{}', 1),
  ('rado-diastar', 'Rado', 'DiaStar', '{}', 1),
  ('rado-true', 'Rado', 'True', '{}', 1),
  ('rado-true-square', 'Rado', 'True Square', '{}', 2),
  ('rado-centrix', 'Rado', 'Centrix', '{}', 1),
  ('rado-ceramica', 'Rado', 'Ceramica', '{}', 1),
  ('rado-integral', 'Rado', 'Integral', '{}', 1),
  ('mido-ocean-star', 'Mido', 'Ocean Star', '{}', 1),
  ('mido-multifort', 'Mido', 'Multifort', '{}', 1),
  ('mido-baroncelli', 'Mido', 'Baroncelli', '{}', 1),
  ('mido-commander', 'Mido', 'Commander', '{}', 1),
  ('mido-belluna', 'Mido', 'Belluna', '{}', 1),
  ('bell-ross-br-01', 'Bell & Ross', 'BR 01', '{}', 1),
  ('bell-ross-br-03', 'Bell & Ross', 'BR 03', '{}', 1),
  ('bell-ross-br-05', 'Bell & Ross', 'BR 05', '{}', 1),
  ('bell-ross-br-s', 'Bell & Ross', 'BR S', '{}', 1),
  ('bell-ross-br-v2', 'Bell & Ross', 'BR V2', array['Vintage BR V2'], 1),
  ('bell-ross-br-126', 'Bell & Ross', 'BR 126', '{}', 1),
  ('swatch-moonswatch', 'Swatch', 'MoonSwatch', array['Bioceramic MoonSwatch'], 1),
  ('swatch-scuba-fifty-fathoms', 'Swatch', 'Scuba Fifty Fathoms', '{}', 1),
  ('swatch-sistem51', 'Swatch', 'Sistem51', '{}', 1),
  ('swatch-irony', 'Swatch', 'Irony', '{}', 1),
  ('swatch-skin', 'Swatch', 'Skin', '{}', 1),
  ('swatch-big-bold', 'Swatch', 'Big Bold', '{}', 1),
  ('chopard-mille-miglia', 'Chopard', 'Mille Miglia', '{}', 1),
  ('chopard-alpine-eagle', 'Chopard', 'Alpine Eagle', '{}', 1),
  ('chopard-l-u-c', 'Chopard', 'L.U.C', '{}', 1),
  ('chopard-happy-sport', 'Chopard', 'Happy Sport', '{}', 1),
  ('chopard-happy-diamonds', 'Chopard', 'Happy Diamonds', '{}', 1),
  ('chopard-imperiale', 'Chopard', 'Imperiale', '{}', 1)
on conflict (id) do update
  set brand = excluded.brand,
      name = excluded.name,
      aliases = excluded.aliases,
      rank = excluded.rank;
-- END GENERATED watch_models

-- ---------------------------------------------------------------------------
-- watch_references: model link and the facts that narrow a price
-- ---------------------------------------------------------------------------

alter table public.watch_references
  add column model_id text references public.watch_models (id) on delete set null,
  add column dial_color text not null default 'unknown'
    check (dial_color in ('black', 'white', 'silver', 'grey', 'blue', 'green', 'cream', 'champagne', 'gold', 'brown', 'red', 'orange', 'yellow', 'pink', 'purple', 'turquoise', 'other', 'unknown')),
  add column case_material text not null default 'unknown'
    check (case_material in ('steel', 'titanium', 'yellow_gold', 'rose_gold', 'white_gold', 'platinum', 'two_tone', 'ceramic', 'bronze', 'carbon', 'resin', 'other', 'unknown')),
  add column size_mm numeric(4, 1) check (size_mm is null or size_mm > 0),
  add column years text not null default '';

create index watch_references_model_id_idx
  on public.watch_references (model_id)
  where model_id is not null;

-- Only reviewed references get a model. The market-pricing function lets any signed-in
-- user add a reference with their own brand and model text, so matching on that text
-- would let one person move everyone's estimate.
create or replace function private.link_known_references()
returns void
language sql
security definer
set search_path = ''
as $$
  -- 'unknown' dial: sold in several colors, or the reference code is not certain.
  update public.watch_references r
  set model_id = f.model_id,
      dial_color = f.dial_color,
      case_material = f.case_material,
      size_mm = nullif(regexp_replace(coalesce(wc.case_size, ''), '[^0-9.]', '', 'g'), '')::numeric,
      years = f.years
  from (values
    ('rolex-submariner-124060', 'rolex-submariner', 'black', 'steel', '2020-'),
    ('rolex-submariner-126610ln', 'rolex-submariner', 'black', 'steel', '2020-'),
    ('rolex-datejust-126300', 'rolex-datejust', 'unknown', 'steel', '2017-'),
    ('rolex-datejust-126334', 'rolex-datejust', 'unknown', 'steel', '2017-'),
    ('rolex-daytona-126500ln', 'rolex-daytona', 'unknown', 'steel', '2023-'),
    ('rolex-gmt-master-ii-126710blnr', 'rolex-gmt-master-ii', 'black', 'steel', '2019-'),
    ('omega-speedmaster-professional', 'omega-speedmaster-professional', 'black', 'steel', '2021-'),
    ('omega-speedmaster-sapphire', 'omega-speedmaster-professional', 'black', 'steel', '2021-'),
    ('omega-seamaster-300m', 'omega-seamaster-diver-300m', 'black', 'steel', '2018-'),
    ('omega-constellation-39', 'omega-constellation', 'silver', 'steel', ''),
    ('tudor-black-bay-58', 'tudor-black-bay-58', 'black', 'steel', '2018-'),
    ('tudor-black-bay-79230n', 'tudor-black-bay', 'black', 'steel', '2016-'),
    ('tudor-pelagos-25600tn', 'tudor-pelagos', 'black', 'titanium', '2015-'),
    ('patek-nautilus-5711', 'patek-philippe-nautilus', 'blue', 'steel', '2006-2021'),
    ('patek-nautilus-5711-014', 'patek-philippe-nautilus', 'green', 'steel', '2021'),
    ('patek-aquanaut-5167a', 'patek-philippe-aquanaut', 'black', 'steel', '2007-'),
    ('patek-calatrava-5227g', 'patek-philippe-calatrava', 'cream', 'white_gold', '2013-'),
    ('ap-royal-oak-15500', 'audemars-piguet-royal-oak', 'blue', 'steel', '2019-'),
    ('ap-royal-oak-15500-blue', 'audemars-piguet-royal-oak', 'unknown', 'steel', '2019-'),
    ('ap-royal-oak-offshore', 'audemars-piguet-royal-oak-offshore', 'blue', 'steel', ''),
    ('cartier-santos-medium', 'cartier-santos', 'silver', 'steel', '2018-'),
    ('cartier-santos-large', 'cartier-santos', 'silver', 'steel', '2018-'),
    ('cartier-tank-must', 'cartier-tank-must', 'silver', 'steel', '2021-'),
    ('seiko-skx007', 'seiko-skx', 'black', 'steel', '1996-2019'),
    ('seiko-5-sports-srpd55', 'seiko-5-sports', 'black', 'steel', '2019-'),
    ('seiko-presage-srpb41', 'seiko-cocktail-time', 'blue', 'steel', '2017-'),
    ('grand-seiko-snowflake', 'grand-seiko-snowflake', 'white', 'titanium', '2017-'),
    ('grand-seiko-heritage-sbgh273', 'grand-seiko-heritage', 'blue', 'steel', ''),
    ('grand-seiko-evolution-9', 'grand-seiko-evolution-9', 'white', 'steel', '2021-'),
    ('breitling-navitimer', 'breitling-navitimer', 'blue', 'steel', '2022-'),
    ('breitling-navitimer-46', 'breitling-navitimer', 'black', 'steel', '2022-'),
    ('breitling-superocean', 'breitling-superocean', 'black', 'steel', '2022-'),
    ('casio-gshock-oak', 'casio-g-shock-ga-2100', 'black', 'resin', '2019-'),
    ('casio-gshock-gm2100', 'casio-g-shock-ga-2100', 'black', 'steel', '2021-'),
    ('iwc-portugieser', 'iwc-portugieser-chronograph', 'white', 'steel', '2020-'),
    ('iwc-portugieser-automatic', 'iwc-portugieser', 'silver', 'steel', '2015-'),
    ('jlc-reverso', 'jaeger-lecoultre-reverso', 'silver', 'steel', ''),
    ('jlc-reverso-tribute', 'jaeger-lecoultre-reverso', 'unknown', 'steel', ''),
    ('panerai-luminor', 'panerai-luminor-marina', 'black', 'steel', '2016-'),
    ('panerai-luminor-due', 'panerai-luminor-due', 'unknown', 'unknown', ''),
    ('tag-heuer-monaco', 'tag-heuer-monaco', 'blue', 'steel', '2015-'),
    ('tag-heuer-carrera', 'tag-heuer-carrera', 'black', 'steel', '2023-')
  ) as f (id, model_id, dial_color, case_material, years)
  left join public.watch_catalog wc on wc.id = f.id
  where r.id = f.id;
$$;

revoke all on function private.link_known_references() from public, anon, authenticated;

select private.link_known_references();

-- seed.sql fills watch_references after the migrations, so the seed must link them too.
alter function public.seed_bundled_market_prices() set schema private;
revoke all on function private.seed_bundled_market_prices() from public, anon, authenticated, service_role;

create function public.seed_bundled_market_prices()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer := private.seed_bundled_market_prices();
begin
  perform private.link_known_references();
  return v_count;
end;
$$;

revoke all on function public.seed_bundled_market_prices() from public, anon, authenticated;
grant execute on function public.seed_bundled_market_prices() to service_role;

-- ---------------------------------------------------------------------------
-- estimate_watch_value: the only source of a scan's price
-- ---------------------------------------------------------------------------

-- Metal moves a price far more than dial color, so a metal match is tried on its own
-- before the whole model. The low and high are quartiles across versions, so one gold
-- version does not stretch the range of a steel model.
create or replace function public.estimate_watch_value(
  p_model_id text,
  p_dial_color text default 'unknown',
  p_case_material text default 'unknown',
  p_reference_id text default null
)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with latest as (
    select
      d.smoothed_usd as value,
      least(coalesce(d.p25_usd, d.smoothed_usd), d.smoothed_usd) as low,
      greatest(coalesce(d.p75_usd, d.smoothed_usd), d.smoothed_usd) as high,
      case
        when p_reference_id is not null then 0
        when p_case_material <> 'unknown' and r.case_material <> p_case_material then 2
        when p_dial_color <> 'unknown' and r.dial_color <> p_dial_color then 1
        else 0
      end as distance
    from public.watch_references r
    cross join lateral (
      select p.smoothed_usd, p.p25_usd, p.p75_usd
      from public.watch_price_daily p
      where p.reference_id = r.id
      order by p.priced_on desc
      limit 1
    ) d
    where d.smoothed_usd > 0
      and r.model_id = p_model_id
      and (p_reference_id is null or r.id = p_reference_id)
  )
  select case when count(*) = 0 then null else jsonb_build_object(
    'value_cents', round(percentile_cont(0.5) within group (order by value)::numeric * 100)::bigint,
    'low_cents', round(percentile_cont(0.25) within group (order by low)::numeric * 100)::bigint,
    'high_cents', round(percentile_cont(0.75) within group (order by high)::numeric * 100)::bigint,
    'currency_code', 'USD',
    'basis', case when p_reference_id is null then 'model' else 'reference' end
  ) end
  from latest
  where distance = (select min(distance) from latest);
$$;

revoke all on function public.estimate_watch_value(text, text, text, text) from public, anon;
grant execute on function public.estimate_watch_value(text, text, text, text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- watch_scans: what the AI read, what code matched, and what the person picked
-- ---------------------------------------------------------------------------

create table public.watch_scans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  traits jsonb not null,
  match jsonb not null,
  model_used text not null,
  -- Set only by the person. A null here means the match was never confirmed.
  chosen_model_id text references public.watch_models (id) on delete set null,
  chosen_reference_id text references public.watch_references (id) on delete set null,
  -- A temporary copy for drawing. The hash stops the owner from swapping the file, because
  -- the picture drawn from it is shown to everyone.
  photo_path text,
  photo_sha256 text,
  created_at timestamptz not null default now(),
  constraint watch_scans_photo_hash_chk check ((photo_path is null) = (photo_sha256 is null))
);

create index watch_scans_user_created_idx on public.watch_scans (user_id, created_at desc);
create index watch_scans_photo_age_idx on public.watch_scans (created_at) where photo_path is not null;

-- ---------------------------------------------------------------------------
-- watch_artworks: one generated picture per look, shared and ownerless
-- ---------------------------------------------------------------------------

create table public.watch_artworks (
  key text primary key,
  model_id text not null references public.watch_models (id) on delete cascade,
  dial_color text not null,
  case_material text not null,
  bezel_type text not null,
  strap_type text not null,
  status text not null check (status in ('pending', 'ready', 'failed')),
  storage_path text,
  -- What the finished picture cost. ai_calls has every try.
  cost_usd numeric(12, 6) check (cost_usd >= 0),
  -- Also the claim's token: only the holder of the latest attempt may finish the row.
  attempts smallint not null default 0 check (attempts between 0 and 3),
  started_at timestamptz not null default now(),
  error_code text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint watch_artworks_ready_has_file_chk check (status <> 'ready' or storage_path is not null)
);

create index watch_artworks_model_id_idx on public.watch_artworks (model_id);

create trigger watch_artworks_set_updated_at
before update on public.watch_artworks
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- scan_review_queue: models the AI named that we do not have
-- ---------------------------------------------------------------------------

create table public.scan_review_queue (
  brand_key text not null,
  name_key text not null,
  brand text not null,
  name text not null,
  seen_count integer not null default 1 check (seen_count > 0),
  status text not null default 'open' check (status in ('open', 'added', 'rejected')),
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  primary key (brand_key, name_key)
);

create index scan_review_queue_open_idx
  on public.scan_review_queue (seen_count desc)
  where status = 'open';

create or replace function public.queue_unlisted_model(p_brand text, p_name text)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.scan_review_queue as q (brand_key, name_key, brand, name)
  select lower(b), lower(n), b, n
  from (
    select left(btrim(regexp_replace(p_brand, '\s+', ' ', 'g')), 120) as b,
           left(btrim(regexp_replace(p_name, '\s+', ' ', 'g')), 120) as n
  ) cleaned
  on conflict (brand_key, name_key) do update
    set seen_count = q.seen_count + 1,
        last_seen_at = now();
$$;

revoke all on function public.queue_unlisted_model(text, text) from public, anon, authenticated;
grant execute on function public.queue_unlisted_model(text, text) to service_role;

-- ---------------------------------------------------------------------------
-- ai_calls: artwork calls, and dollars instead of whole cents
-- ---------------------------------------------------------------------------

-- A scan costs about $0.0005, which whole cents store as 0 or as 20 times too much.
-- Rows from before this migration were rounded up to a cent, so they stay too high.
-- Null means the provider may have billed a failed call without saying how much.
alter table public.ai_calls rename column cost_cents to cost_usd;
alter table public.ai_calls
  alter column cost_usd type numeric(12, 6) using cost_usd / 100.0,
  alter column cost_usd drop not null,
  add column kind text not null default 'scan' check (kind in ('scan', 'artwork'));

-- Failed calls do not count, so a provider outage never uses up a person's scans. A
-- 'pending' row older than 5 minutes belongs to a function that died.
create or replace function private.ai_calls_used_24h(p_user_id uuid, p_kind text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from public.ai_calls
  where user_id = p_user_id
    and kind = p_kind
    and created_at >= now() - interval '24 hours'
    and (status = 'ok' or (status = 'pending' and created_at > now() - interval '5 minutes'));
$$;

revoke all on function private.ai_calls_used_24h(uuid, text) from public, anon, authenticated;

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
  v_limit integer := case when private.has_paid_entitlement(p_user_id) then 50 else 5 end;
  v_used integer;
  v_call_id uuid;
begin
  perform pg_advisory_xact_lock(hashtext('ai_quota:' || p_user_id::text));
  v_used := private.ai_calls_used_24h(p_user_id, 'scan');

  if v_used >= v_limit then
    insert into public.ai_calls (user_id, provider, model, status, error_code)
    values (p_user_id, 'quota', 'none', 'quota_exceeded', 'rate_limited');

    return jsonb_build_object(
      'allowed', false,
      'limit_24h', v_limit,
      'remaining_24h', 0
    );
  end if;

  insert into public.ai_calls (user_id, provider, model, status)
  values (p_user_id, p_provider, p_model, 'pending')
  returning id into v_call_id;

  return jsonb_build_object(
    'allowed', true,
    'call_id', v_call_id,
    'limit_24h', v_limit,
    'remaining_24h', greatest(0, v_limit - v_used - 1)
  );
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

  v_ai_used := private.ai_calls_used_24h(v_uid, 'scan');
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

-- ---------------------------------------------------------------------------
-- claim_watch_artwork: one winner per look
-- ---------------------------------------------------------------------------

-- Returns status claimed, pending, ready, failed (3 attempts used) or capped. The caller
-- draws only on 'claimed'. p_stale_after must be longer than the slowest draw.
create or replace function public.claim_watch_artwork(
  p_user_id uuid,
  p_key text,
  p_look jsonb,
  p_ai_model text,
  p_daily_limit integer,
  p_stale_after interval default interval '4 minutes'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.watch_artworks;
  v_attempt smallint;
  v_call_id uuid;
  v_capped boolean;
begin
  perform pg_advisory_xact_lock(hashtext('artwork_cap:' || p_user_id::text));
  v_capped := private.ai_calls_used_24h(p_user_id, 'artwork') >= p_daily_limit;

  if not v_capped then
    insert into public.watch_artworks as a (
      key, model_id, dial_color, case_material, bezel_type, strap_type, status, attempts
    )
    values (
      p_key, p_look ->> 'model_id', p_look ->> 'dial_color', p_look ->> 'case_material',
      p_look ->> 'bezel_type', p_look ->> 'strap_type', 'pending', 1
    )
    on conflict (key) do update
      set status = 'pending',
          attempts = a.attempts + 1,
          started_at = now(),
          error_code = null
      where a.attempts < 3
        and (a.status = 'failed' or (a.status = 'pending' and a.started_at < now() - p_stale_after))
    returning a.attempts into v_attempt;
  end if;

  if v_attempt is not null then
    insert into public.ai_calls (user_id, provider, model, status, kind)
    values (p_user_id, 'openai', p_ai_model, 'pending', 'artwork')
    returning id into v_call_id;
    return jsonb_build_object('status', 'claimed', 'attempt', v_attempt, 'call_id', v_call_id);
  end if;

  select * into v_row from public.watch_artworks where key = p_key for update;
  if v_row.status = 'ready' then
    return jsonb_build_object('status', 'ready', 'storage_path', v_row.storage_path);
  end if;
  if v_row.status = 'pending' and v_row.started_at >= now() - p_stale_after then
    return jsonb_build_object('status', 'pending');
  end if;
  if v_row.attempts >= 3 then
    update public.watch_artworks set status = 'failed' where key = p_key and status <> 'failed';
    return jsonb_build_object('status', 'failed');
  end if;
  -- Not capped here means another caller took or released the row a moment ago: ask again.
  return jsonb_build_object('status', case when v_capped then 'capped' else 'pending' end);
end;
$$;

revoke all on function public.claim_watch_artwork(uuid, text, jsonb, text, integer, interval) from public, anon, authenticated;
grant execute on function public.claim_watch_artwork(uuid, text, jsonb, text, integer, interval) to service_role;

-- ---------------------------------------------------------------------------
-- RLS, grants
-- ---------------------------------------------------------------------------

alter table public.watch_models enable row level security;
alter table public.watch_scans enable row level security;
alter table public.watch_artworks enable row level security;
alter table public.scan_review_queue enable row level security;

create policy watch_models_select_authenticated
on public.watch_models
for select
to authenticated
using ((select auth.uid()) is not null);

create policy watch_scans_select_own
on public.watch_scans
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy watch_scans_update_own_pick
on public.watch_scans
for update
to authenticated
using ((select auth.uid()) = user_id)
with check (
  (select auth.uid()) = user_id
  and (
    chosen_reference_id is null
    or exists (
      select 1 from public.watch_references r
      where r.id = chosen_reference_id and r.model_id = chosen_model_id
    )
  )
);

revoke all on public.watch_models from public, anon, authenticated;
revoke all on public.watch_scans from public, anon, authenticated;
revoke all on public.watch_artworks from public, anon, authenticated;
revoke all on public.scan_review_queue from public, anon, authenticated;

grant select on public.watch_models to authenticated;
grant select on public.watch_scans to authenticated;
grant update (chosen_model_id, chosen_reference_id) on public.watch_scans to authenticated;
-- watch_artworks and scan_review_queue have no client policy or grant: service_role only.
grant select, insert, update, delete on public.watch_models to service_role;
grant select, insert, update, delete on public.watch_scans to service_role;
grant select, insert, update, delete on public.watch_artworks to service_role;
grant select, insert, update, delete on public.scan_review_queue to service_role;

-- ---------------------------------------------------------------------------
-- Storage: a public bucket with no client policy, so only service_role can write
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('watch-artwork', 'watch-artwork', true, 10485760, array['image/png'])
on conflict (id) do nothing;
