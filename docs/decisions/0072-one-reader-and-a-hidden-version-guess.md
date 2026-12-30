# 0072: One strong reader, and a version guess that only picks listings

Status: proposed December 29, 2026. Changes 0065 and 0071. Not deployed.

## Decision

- **One reader.** `gpt-6.2-sol` reads the photo. `gpt-6.1-terra` steps in when it fails. A scan is sure when one model on our list fits. The code for a second reader is removed.
- **The guess stays hidden.** The AI's guesses at the version choose which eBay listings set the price. The scan never shows them. The price is labelled `Estimated from similar watches`, and its range is at least 1.25x either way.
- **Order of price searches.** First guess, the same without its strap code (`CV2010.BA0794` is a `CV2010`), the other guesses, then the model filtered by metal and dial, then the model. The first guess is asked alone, because it often answers. The other guesses go together, then the three model searches, so seven searches take three waits instead of seven.
- **An eBay outage is not "no price".** Our answer of "none" is kept for 30 days. When eBay did not answer, the search is marked failed and tried again after an hour.
- **OpenRouter.** A model id with a `/`, such as `openai/gpt-6.2-sol`, goes to OpenRouter with `OPENROUTER_API_KEY`. It must have a price in `read.ts`, so every call counts toward the daily cap. Pictures and web price searches still use OpenAI.
- **One optional question.** `Know the reference?` replaces the three suggested versions. A typed reference is priced from its own listings.
- **Movement numbers.** Casio `3208`, Citizen `U600` and "Cal. 1040" name what is inside a watch, so they never price one.
- **No photo goes to eBay.** Image search added nothing measurable over the guess, so `EBAY_IMAGE_SEARCH` and its code are gone.

## Evidence

Studied photos only. These shaped the rules, so expect lower numbers on new ones.

| 203 photos | Said sure | Sure and right | At most one tap | Median | Cost |
|---|---|---|---|---|---|
| `gpt-6.1-terra` and `gpt-6-luna` agree (before) | 156 | 153 | 191 | 6.7 to 7.9 s | $0.0040 |
| `gpt-6.2-sol` alone (now) | 195 | 190 | 193 | 4.5 s | $0.0061 |

| 83 watches with a known version | Within 25% | In range | Median error |
|---|---|---|---|
| Model name only (before) | 41 | 54 | 27% |
| Metal and dial filter | 52 | 62 | 17% |
| Lookalike photos on eBay | 63 | 66 | 11% |
| Version guess, then metal and dial (now) | 67 | 57, before the wider range | 5% |

The right answer is that version's own eBay asking price, not a sold price.

Low thinking is the only change found that makes a scan much faster. It is not used, because it was right less often. Same 191 studied photos:

| Thinking | Median | Slowest 5% | Sure and right | Sure and wrong | First version guess right | Cost |
|---|---|---|---|---|---|---|
| Default (now) | 4.5 s | 8.1 s | 178 | 5 | 59 of 120 | $0.0061 |
| Low | 2.6 s | 3.5 s | 174 | 8 | 52 of 120 | $0.0057 |

A photo of at most 1,024 px was no faster. With two watches in one photo, the larger one was named 12 times out of 12, on test photos joined from two single ones. Our own server code takes about 30 ms on a local stack, so the AI call is nearly the whole wait.

Hard photos, read once each. These are small sets:

| Photos | Result |
|---|---|
| No watch, 11 (1 clock photo, 9 app drawings, 1 near-black) | 11 ended as no watch |
| Watches we do not list, 11 (8 Raketa, 3 pocket watches) | 0 sure answers. The app asks the person to check the name |
| Nomos, 6, 4 from the back | 6 sure and right |

## Tried and dropped

- Lookalikes on top of the guess, or to check it: no real change.
- One question about movement, size, year, strap or gender, answered perfectly: no real change.
- Checking the guess against listing titles: no real change.

## Risks

- Two of the 203 were Grand Seikos filed under Seiko. Code now moves them to their own brand.
- One reader is wrong while sure on 5 of 203, against 3 of 203 for two.
- The guess names the right version for about half of these watches. When it is wrong the price can be too, inside a range that looks reasonable.
- The scan does not notice modified watches. A custom dial on a Raketa case was read as a Raketa Polar.
- The sealed photos have not been scored. Do not ship before they are.
- A cold price takes 1 to 7 of the 5,000 eBay calls we get each day.
