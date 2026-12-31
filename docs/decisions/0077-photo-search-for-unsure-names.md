# 0077: Photo search when the AI is unsure of the name

Status: accepted for staging, December 30, 2026. Production needs separate approval. Adds to 0072.

## Context

A Seiko was named "Automatic Power Reserve". Its dial prints no model name, and the AI has no web access. Google's reverse image search found it quickly.

## Decision

- **The AI rates its own name.** `name_confidence` runs from 0 to 1.
- **Descriptive words are not a name.** "Automatic Power Reserve" and "21 Jewels" count as no name, whatever the confidence.
- **Unsure photos are searched.** No usable name, or confidence under 0.9, sends the photo to Google Cloud Vision Web Detection. A photo with no sign of a watch is not sent.
- **The AI looks twice.** It reads the photo again with the page titles as untrusted data.
- **A new name needs proof.** A page must contain it, and it must be rated higher than the first name. Otherwise the first reading stands.
- **A failure changes nothing.** If Google is down or the cap is reached, the scan answers with its first reading.
- **1,000 searches a month.** That is Google's free allowance. After it, a search costs $0.0035. We record $0.0035 for every search, so spending is never undercounted.

## Evidence

200 studied photos of listed watches, `openai/gpt-6.2-sol`, read once each with `tools/scan-lab/confidence.ts`. 12 were not right.

| Cutoff | Photos looked up | Misses among them |
|---|---|---|
| No name only | 3 | 3 of 12 |
| 0.7 | 3 | 3 of 12 |
| 0.8 | 5 | 3 of 12 |
| 0.9 (now) | 9 | 4 of 12 |
| 0.95 | 11 | 5 of 12 |

Confidence is a weak signal: 8 of the 12 misses were rated 0.9 or higher. On 44 photos read with and without the new field, the same number of names were right (43).

Not measured: how often the search finds the right name. No Google key existed when this was built.

## Consequences

- A looked-up scan waits for Google and a second AI read. One read has a 4 s median.
- The photo goes to Google. The privacy policy and the App Store privacy label must say so before a production key is set.
- Confidently wrong names are not caught. Looking up every name that is not on our list would reach 2 more of the 12.
