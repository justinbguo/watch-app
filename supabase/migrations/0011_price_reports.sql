-- Lets the app explain a price, and lets a guessed version be checked against the color in the photo.

-- What was searched, how many listings counted, and why the others did not. Holds web listings only: eBay's may not be stored.
alter table public.watch_online_prices add column report jsonb;

-- The color most sellers of this version name. Null when too few name one.
alter table public.ebay_version_prices add column dial_color text;
