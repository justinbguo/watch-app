# 0066: Unlisted watches and online prices

## Status

Accepted December 28, 2026. Adds to 0065. Replaces the on-demand lookup in 0064.

## Decision

A scan of a watch that is not on our list still gets a picture and, when enough listings exist, a price.

1. **Private pictures.** The picture is drawn from that person's photo and belongs to the scan. It sits in the private `watch-photos` bucket and is served by a 7-day signed link, so account deletion removes it. It never joins the shared look table: nobody has checked the name.
2. **Online prices.** `watch-price` runs when a scan has a name but no price, listed or not. An AI with web search only collects listings. Code checks them and works out the price (`_shared/scan/price.ts`), so the AI's own idea of a value is never used.
3. **Review queue.** `scan_review_open` groups spellings and sorts by how often each was seen. `review_scanned_model` adds a name to `watch_models` or rejects it. Old private pictures stay private.

A price needs at least 3 listings from at least 2 sellers, in US dollars, on pages the search opened, with every word of the model name in the title. Listings outside half to double the middle price are dropped. There is no price when the dearest is over twice the cheapest. Otherwise the app says `No estimate yet`.

Prices are shared by brand, name and case metal. A price lasts 30 days, "none" lasts 30 days, and a failed search waits an hour. Each person can start 10 new searches a day.

The app saves the watch without waiting. A late price fills in only if the watch has no value and kept its name. The app links to the listings, because OpenAI's search terms ask for visible, clickable sources.

Chrono24, WatchCharts, WatchBase, eBay and Reddit are blocked in the search and again in code. eBay listings come only through its API: see 0070.

## Why

`market-pricing` invented a price from the letters of the name when its search failed. The app's call to it was also always refused, so nothing depended on it. It is deleted.

Measured December 28, 2026 with `gpt-6-luna` on 20 watches not used to shape the rules, two runs each. The marks were written first.

| | Result | Mark |
|---|---|---|
| Priced in run 1 | 14 of 20 | 12 |
| Repeats within 25% | 10 of 11 | 80% |
| Average cost | $0.039 | $0.05 |
| Sampled listings that match the page exactly | 16 of 20 | 90%, missed |

The first two rows replay the saved listings through the final rules, which count a shop's repeated listing once.

`gpt-6.1-terra` cost $0.097 a lookup and hit rate limits that scans share.

## Limits

- The page check missed its mark in both rounds. Of 40 listings, 32 matched, 4 were within 10%, 1 was an auction's starting bid and 3 were gone or showed no price. None showed a different watch.
- These are asking prices, not sold prices. A licensed sold-price source is still needed.
- One price covers every version of a model in that metal.
- A search takes 20 to 35 seconds, and 74 at most in tests.
