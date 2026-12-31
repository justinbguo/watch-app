# 0074: Color in prices, and a page that explains each price

Status: accepted December 30, 2026. Changes 0070 to 0073.

A silver Timex T80 was priced from three web listings, none of them described as silver. The scan had read "silver", but the price search dropped it. Nothing in the app showed that, or that the phone was using a server with no eBay keys.

## Decision

- **Color is part of the search.** The dial color goes into the eBay and web searches and the saved price's key. A listing that names only another color is left out. A listing that names no color still counts.
- **Special editions are left out** unless the photo shows one. This covers collaborations and smaller versions such as Mini and Teeny Tiny.
- **One watch counts once.** Two used listings are the same watch when their titles match, have 6 or more words, and their prices are within 10%.
- **Too few in your color.** The search runs again over all colors, and the app says "Too few match your color, so other colors count too." With too few of any color, there is no price.
- **A guessed version is checked against the photo.** `ebay_version_prices.dial_color` holds the color most of its sellers name. If that is another color, the guess is skipped.
- **Every price can be explained.** `watch-price` returns `report`: what we read, each search, and each listing with the reason it was left out. `PriceReportTray` shows it from `How we got this price`. The report may show a guessed version as a search, labelled as a guess. The app never says the watch is that version.
- **eBay listings are never stored.** `watch_online_prices.report` holds web listings and the counts. eBay's own listings appear only in the answer to the search that found them, and the app keeps them in memory only.
- **An unlisted watch's price has basis `model`.** We know its name, not its exact version.
- **Test builds name their server** in the report and in Settings. Each server keeps its own sign-in, so a phone can change servers.

## Evidence

Old and new rules on the same eBay answers. These are asking prices, not sold prices.

| Set | Known price | Within 25% before | Now | In range before | Now | Calls each before | Now |
|---|---|---|---|---|---|---|---|
| 22 inexpensive watches | 17 | 7 | 11 | 7 | 16 | 1.00 | 1.00 |
| 123 studied watches | 83 | 72 | 71 | 73 | 72 | 1.49 | 1.50 |

The studied watch that was lost is a Daytona 6265. `tools/scan-lab/color-lab.ts` repeats the test.

## Limits

- Sellers often leave the color out, so a price can still include other colors with no notice.
- A color is read from the title only. A title that names the wrong color is believed.
- A saved price shows its eBay counts but not its eBay listings.
