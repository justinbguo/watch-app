# 0079: Price the exact watch, not one with the same model name

Status: accepted for staging, December 31, 2026. Production needs separate approval. Adds to 0072 and 0078.

## Context

A steel JLC Master Control perpetual calendar (`Q4178180`) was priced at $14,900. The search used only `Master Control`, so ten plainer watches set the price. The one right listing, at $43,139, was dropped as new stock. The web search never ran, because eBay had already answered.

## Decision

- **Complications stay with the name.** `features.ts` reads them from the photo. A listing must name a rare one (perpetual or annual calendar, tourbillon, minute repeater, split seconds). A plain watch never takes a listing that names one. On quartz brands `perpetual calendar` is ordinary and is ignored.
- **Chronograph, GMT and world time are softer.** Many sellers leave them out. They narrow the listings only when 3 listings from 2 sellers say them.
- **A rare watch needs its reference.** It comes from what eBay sellers print, else from a web lookup that 2 sites agree on. eBay and the web are then searched for that reference.
- **No similar-watch fallback for a rare watch.** Our own model estimate is not used. It shows real listings or `No estimate yet`.
- **A rare watch is one version.** Its listings must sit within 2x of each other.
- **The price key holds the complications**, so prices saved before this are not reused.

## Evidence

`tools/scan-lab/comps-lab.ts`, old rules against new on the same live eBay listings for 198 saved scans:

| | Old | New |
|---|---|---|
| Listings for the wrong model | 76 of 3,687 (2.1%) | 51 of 3,234 (1.6%) |
| Within 25% of the reference's price | 72 of 84 | 73 of 84 |
| Priced from eBay | 192 of 195 | 191 of 195 |

The one eBay price lost is the JLC. With the web search it priced at $44,400 twice. Its retail price is $45,700.

Requiring chronograph and world time in every title was tried first. It lost 12 Casio, Citizen and Tissot prices.

## Consequences

- A rare watch can take about 30 seconds and 3 paid searches: the lookup and up to 2 listing searches.
- A rare watch with several references, such as a Patek perpetual calendar, still shows `Estimated from similar watches`. Those are perpetual calendars only.
- A model whose name holds the complication, such as `Slimline Perpetual Calendar`, is priced as before.
