# 0073: Fewer eBay calls, and old prices that stay

Status: proposed December 30, 2026. Changes 0070 and 0072. Not deployed.

eBay allows 5,000 searches a day, shared by everyone.

## Decision

- **One search at a time.** A later search runs only when the earlier ones give no price.
- **One price per version.** `ebay_version_prices` keeps our calculated price for each version searched, for 30 days. A scan with another dial color, or a person who types the reference, uses it again. It never holds eBay's listings. A guessed version is still labelled `Estimated from similar watches`.
- **A miss is shared between guesses only.** A person who types a reference gets a new search.
- **A daily budget.** We count our own calls, because eBay's counter runs hours late. We stop at 4,900. Past 4,000, only watches with no price are searched.
- **An old price stays.** Before, a refresh that failed erased the price. Now the old price is served for up to 180 days, and the app shows its date once it is more than 30 days old. The refresh is tried again after an hour. When eBay answers and too few listings agree, the price is still cleared.

## Evidence

124 studied watches, 83 with a known version, on the same listings. These are asking prices, not sold prices.

| Order of searches | Calls each | Most | Priced | Within 25% | In range |
|---|---|---|---|---|---|
| Later searches together, 50 listings (before) | 1.93 | 6 | 121 | 72 | 73 |
| One at a time, 50 listings (now) | 1.51 | 5 | 121 | 72 | 73 |
| One at a time, 200 listings | 1.48 | 5 | 122 | 69 | 70 |
| First guess, then one page of 200 for the model | 1.32 | 3 | 122 | 69 | 71 |

Pages of 200 saved few calls and scored 3 watches lower, so searches still ask for 50. `tools/scan-lab/calls-lab.ts` repeats the test.

At 1.51 calls, 4,900 calls price about 3,200 new watches a day. Shared version prices add to that. The saving depends on how often people scan the same versions, so it is not measured yet. The `ebay_calls` property on `watch_price_searched` will show it.

One search at a time is slower when the first ones fail: 87 of 124 watches need one search, and 4 need four or five.
