# 0057: Onboarding polish and a full empty Collection

Date: 2026-12-25

## Context

Feedback on 0056: the welcome page had dead space, its tags blended into the green, and the scan tags crossed the frame. The stacked community cards did not read as swipeable. The rescue offer showed half a gift box. A new collector landed on a prompt instead of the app. The identifying and price pages looked unfinished.

## Decision

- Lead the welcome page with the logo. Rotate the watch, its price, a sample one-year gain, and one collector reaction. Tags keep fixed spots.
- Set stage tags in solid white or mint with dark ink, and keep them outside the scan frame.
- Replace the card stack with a carousel that shows the edge of the next card.
- Ask for the favorite brand first, show its figures, then scan a watch from that brand. This replaces the mixed set of sample watches.
- Remove `I don’t own a watch yet`. The size question needs at least one watch.
- Show ratings after the community page. TimeBox has none yet, so debug builds show labeled samples and release builds skip the page until `AppRatings.published` is set.
- Ask for a birthday instead of an age range, then show a watch from that year, 1966 to 2013. Every fact has a source in `docs/birth-year-facts.md`. The picker starts at age 13, because child privacy rules apply below it.
- Drop the lid back on the gift, and keep the whole offer on the dark stage with a gold button.
- Always show the full Collection page. A `Start here` bubble points at the `plus`, so the first add teaches the button used for every later one.
- Show a catalog reel that stops on the match while a photo is identified. The reel is decoration: it lands on the result the identifier returned.
- Reveal the scan result in two beats: a price over a labeled watch, then a sheet with the value, trend, and usual range. This was picked from three mockups. It replaces the chart, pricing tiers, About note, and condition.
- Ask for the purchase price as one large amount that works out the gain. The cost basis tray uses the same control.
- Answer the collector back after collection size, price checks, and goal. Collection size uses a 2025 Asmarq survey of 631 watch owners in Japan. A power curve through its 6 and 10 points estimates 7 to 9 and 11 up. The slide says "watch collectors" and shows no source.
- Assume each price lookup takes 5 minutes, twice a week. The slide prints the assumption.
- Keep the size and price-time slides free of controls. They answer the collector; they don't ask again.
- Put onboarding headlines at the top of the stage and drop the bottom sheet, except on Welcome. The paywall and scan result keep a sheet for details only.
- Make onboarding dark in both appearance modes, with white main buttons. White buttons vanish on the Light mode canvas.
- Offer nine marketplaces as note tags, and let collectors save their own. A picked tag is text in the notes, so there is no new watch field.
- Hold the paywall text height across plans, so switching plans moves nothing.
- Drop the emerald ring from the tour. The lit cutout already marks the control.
- Put price alerts after the price-check slide, so the problem comes before the fix.

## Consequences

- A collector who owns no watch has to answer with at least one. Watch for drop-off on the size question.
- A birthday is more personal than an age range. It stays on the device, and analytics get only the year.
- Each January opens a new birth year. Without a fact, that year skips the page.
- Year images are AI-generated from reference photos and show real brands. Check image rights before release.
- Gold now appears on one button. Keep it to the rescue offer.
- The welcome reactions and gains are samples, not real activity or market data.
- The usual range is a placeholder, 8% either side of the estimate. It needs a price source before release.
- A watch with no cutout skips the labels and opens on the sheet.
- The ownership survey covers Japan and counts smartwatches. Its top group is about 6 people. Counts above 10 are weak estimates. The slide's "watch collectors" is a stronger claim than the data supports. Settle the wording before release.
- Marketplace logos are trademarks. Check usage rights before release.
- The price-time slide can contradict a collector who said they check monthly. The frequency answer now feeds no slide.
- Onboarding is two slides longer. Watch `onboarding_step` for drop-off.
- Price alerts are promised but not built. Build them or change the page before release.
