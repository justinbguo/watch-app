# 0068: New watches join the shared list

Status: accepted

## Decision

When someone scans a watch we do not list, the price search also checks its name. The name joins `watch_models` at once when at least 3 listings from at least 2 sellers use the brand and the name. The next scan of that watch, by anyone, is then a listed one: it gets the shared picture and price.

These names are never added by the server. They stay in `scan_review_open` for a person, who uses `review_scanned_model`:

- a name that too few sellers use, such as "550", a misread of the Timex SSQ
- a bare number, or only common words, materials or the brand
- a name whose listings are for a model we already list, such as "Omega Professional"

It costs nothing extra: the listings come from the price search. Each addition writes a `watch_model_added` event. The listings that justified it stay in `watch_online_prices`.

## Limits

- The first owner's private picture stays private, so the shared picture is drawn again on the next scan.
- Watches typed in by hand are not checked. They never go through a scan.
- Two names for one watch can both join. Merge them by hand with an alias.
- To undo an addition, delete its `watch_models` row and set its `scan_review_queue` row to `rejected`.
