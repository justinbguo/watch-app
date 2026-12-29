# 0070: eBay listings come first in a price search

Status: accepted December 29, 2026. Changes 0066.

## Decision

When both eBay keys are set, a price search asks eBay's Browse API before it pays for a web search. The web search runs only while there are too few listings, and both sources count together. Removing the keys turns eBay off. When eBay fails, the web search still runs.

- Each eBay seller counts as one seller. The rules from 0066 still apply: 3 listings, 2 sellers, one vote each.
- With 8 or more eBay listings, the range is the middle half, so a few odd ones cannot block a price.
- Parts, "box only", replicas and other brands are dropped. For a steel watch, so are titles that name solid gold or platinum.
- eBay listings and seller names are used in memory and never stored. The app links to an eBay search page.
- The same listings can put a new name on the shared list (0068).
- A listed model is priced only by one reference number, named by `reference_id` on `watch-price`. A family name such as Eco-Drive or Tank blends many references, so it gets no price until the person picks one. Without a reference, `watch-price` returns `none` and runs no search. Unlisted watches still price by name.
- `ebay-account-deletion` answers eBay's ownership check and accepts its account deletion notices, which eBay requires before it turns on the keys. It deletes nothing, because no eBay user data is stored.

## Risks

- eBay's API terms restrict its data for price modeling, and limit how it is copied and shown beside other content. The owner chose to go ahead on December 29, 2026 without written permission. eBay can revoke the keys.
- Do not train on eBay data. The terms forbid it.
- These are asking prices. Sold prices need the Marketplace Insights API, which eBay opens only to approved partners.
- The middle-half rule and the title filters are untested on real listings.
