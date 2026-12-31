# 0077: Photo search checks every scan's name

Status: accepted for staging, December 30, 2026. Production needs separate approval. Adds to 0072. Replaces the first version of this decision, which searched only unsure names by confidence score.

## Context

A Seiko was named "Automatic Power Reserve". Its dial prints no model name, and the AI has no web access. Google's reverse image search found it quickly.

## Decision

- **Every photo of a watch is searched.** Google Cloud Vision Web Detection returns pages with matching photos. A photo with no sign of a watch is not sent.
- **The AI chooses from those pages.** It reads the photo again with the page titles as untrusted data. It names the model only when a page shows this exact watch, or keeps its own reading.
- **A name needs proof.** The AI's name counts only when one page contains all of its words. Descriptive words such as "Automatic Power Reserve" never count as a name.
- **The AI's confidence is not used.** It was wrong with high confidence too often (see Evidence).
- **A failure changes nothing.** If Google is down or the cap is reached, the scan answers with its first reading.
- **1,000 searches a month.** That is Google's free allowance. After it, a search costs $0.0035. We record $0.0035 for every search, so spending is never undercounted.
- **Cost.** A scan with a watch costs two AI reads (about $0.0082) plus one search, instead of one read.

## Evidence

200 studied photos of listed watches, `openai/gpt-6.2-sol`, read once each with `tools/scan-lab/confidence.ts`. 12 were not right.

| Cutoff | Photos looked up | Misses among them |
|---|---|---|
| No name only | 3 | 3 of 12 |
| 0.7 | 3 | 3 of 12 |
| 0.8 | 5 | 3 of 12 |
| 0.9 (now) | 9 | 4 of 12 |
| 0.95 | 11 | 5 of 12 |

Confidence is a weak signal: 8 of the 12 misses were rated 0.9 or higher. Examples: Citizen Navihawk named Skyhawk at 0.98, Cartier Tank Solo named Tank Must at 0.98, Omega Day-Date named Speedmaster at 0.99. On 44 photos read with and without the new field, the same number of names were right (43).

Not measured: how often the search finds the right name, or how often the AI picks a wrong page name. No Google key existed when this was built. Measure both on the studied photos before production.

## Consequences

- A looked-up scan waits for Google and a second AI read. One read has a 4 s median.
- The photo goes to Google. The privacy policy and the App Store privacy label must say so before a production key is set.
- Confidently wrong names are caught only when Google's pages contradict them. A name that a page happens to contain can still be wrong.
