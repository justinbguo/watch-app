# 0078: Stricter version guesses, and references read from the caseback

Status: accepted for staging, December 30, 2026. Production needs separate approval. Adds to 0072 and 0074.

## Context

A guessed version can price the wrong watch. A HydroConquest scan was priced as a Conquest, and a Timex T80 scan was priced from three outliers. Most people also do not know where their reference number is.

## Decision

- **A bad guess is dropped, not shown.** A guessed reference gives no price when its listings mostly name another model, mostly sit far from the middle price, or name another color. The search goes on by name.
- **Each seller gets one vote** on the middle price and the range.
- **Listings must be the watch.** eBay and web listings both need the brand. Boxes, bezel inserts, parts, replicas and plated or solid-gold versions of a steel watch are left out. Gold fluted bezels and Yacht-Master platinum trim stay in.
- **The cache remembers the model.** `ebay_version_prices.name` says which model a saved guess belongs to, so another model never reuses it.
- **eBay listings are never saved**, including links in the saved price report.
- **The reference tray offers likely references** and reads reference-like codes from a caseback or lug photo. The text is read on the phone, and the photo is not uploaded.
- **A free lookup counts as a fifth of a paid one** against `AI_PRICE_DAILY_LIMIT`. An eBay-only answer no longer uses up the paid quota, and one account still cannot use up the shared eBay calls.
- **The app cannot write system events.** `events` inserts from a signed-in client need its own `user_id`.

## Evidence

`tools/scan-lab/comps-lab.ts`: 197 saved scans, 353 live eBay searches. Prices within 25% of the labelled value went from 69 of 83 (83%) to 71 of 83 (86%). The labels come from the scans themselves and still need checking against the physical watches.

## Consequences

- A rare watch gets `No estimate yet` more often than a wrong number.
- A reference read from a photo is a suggestion. The collector taps it to accept it.
