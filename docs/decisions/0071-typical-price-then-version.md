# 0071: Show a typical price, then price the picked version

Status: accepted December 29, 2026. Changes 0066 and 0070. The suggestions and eBay image search were replaced by 0072.

## Decision

A model name covers versions whose prices can differ tenfold, and a photo rarely settles which one it is. So a scan shows a typical range at once, labelled as typical, and asks one optional question.

- **Suggestions.** The scan offers up to 3 references: the AI's first guess, then two that several eBay sellers print on look-alike watches, then the rest. A reference known to belong to another model is dropped. Nothing is picked for the person.
- **Typical range.** eBay listings by name, middle 80%. Our own estimate is the fallback, so no paid search runs when we have one.
- **Picked version.** Priced from listings that print that reference, middle half with 8 or more. With no price, the typical range stays and the screen says so.
- **Parts.** Titles that say "for" the brand, model or a reference, or that name a second reference of the same length, are dropped. Without this, a Daytona 6265 priced at $1,850 from crowns and pushers.
- **Learning.** The pick is saved on the scan. When 3 sellers print the reference on that model, it joins the shared list.

## Evidence

- 84 labeled photos: the true reference is among the offered versions for 68 (81%). AI guesses alone gave 44 (52%), eBay image search alone 55 (65%).
- 78 labeled watches on live eBay, no paid search: 77 get a typical price and 60 a version price.
- The version price is inside the typical range for 39 of 60 (65%). It is more than 25% from the typical price for 35 of 60. The typical price is a rough guide.

These photos and watches were also used to set the rules, so expect lower numbers on new ones.

## Risks

- `EBAY_IMAGE_SEARCH` sends people's photos to eBay. The privacy policy must say so before it is turned on.
- Prices are what sellers ask, not what watches sold for.
- Three listings are enough for a price, so rare references can be off.
