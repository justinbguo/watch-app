# 0097: Browse every model, and reuse its picture

## Problem

- A scan added the Timex T80 to `watch_models`, but browse and search read only the 42 watches built into the app.
- The reader named the T80's case steel, resin and unknown on three scans. Each answer made a new picture key, so three pictures were drawn for one watch.
- A scan added `Seiko Automatic Power Reserve` as a model. Those words describe features.

## Decision

**Browse.** `browse_watch_models()` returns each model with its oldest picture and one price. It is a definer function because clients cannot read `watch_artworks` or `watch_online_prices`. Only signed-in clients, including anonymous accounts, may call it.

- The price is the daily market price. Without one, it is the middle online price from the last 30 days.
- `ServerWatchStore` keeps the list on disk. It refreshes at launch and when Wishlist or Search opens, at most every 10 minutes. Nothing polls.
- The built-in watches stay first and work offline. A model that covers a built-in watch is not listed twice.
- All shows only watches with a picture. Brand tabs and search show every model. A missing price reads `No estimate yet`.
- A server model shows no chart, size or movement, because the server does not know them.
- `watches.catalog_id` and `wishlist_items.catalog_id` are foreign keys to `watch_catalog`. A model id there would make sync fail, so `SampleWatchReference.catalogID` is `nil` for server models.

**Pictures.** The oldest finished picture wins when model, dial color, bezel type, bezel color and strap are equal. The metal may differ only when one side is unread, or both are silver in color. The bezel color must be known, because it tells gold from steel. No picture is deleted.

**Names.** Feature words such as `automatic`, `power` and `reserve` no longer count as a model name.

## Limits

- A steel watch and a resin watch that share every other detail show one picture if the first was read as unknown.
- Browse shows one picture per model, so it may show another dial color than the one a collector owns.
