# 0077: Photo search checks every scan's name

Status: accepted for staging, December 30, 2026. Production needs separate approval. Adds to 0072. Replaces the first version of this decision, which searched only unsure names by confidence score.

## Context

A Seiko was named "Automatic Power Reserve". Its dial prints no model name, and the AI has no web access. Google's reverse image search found it quickly.

## Decision

- **Every photo of a watch is searched.** Google Cloud Vision Web Detection returns pages with matching photos. The search starts with the first AI read, so it adds no wait of its own. A HEIC photo, or one over 7 MB, is not sent. A reading with no sign of a watch ignores the pages.
- **The pages can confirm the first read.** No second read runs when the first read names a listed model, the pages hold that name, and no page with the same photo names another listed model or another brand.
- **Otherwise the AI chooses from those pages.** It reads the photo again with the page titles as untrusted data. It names the model only when a page shows this exact watch, or keeps its own reading.
- **A name needs proof.** The AI's name counts only when one page contains all of its words, as whole words, and does not name only another brand. Descriptive words such as "Automatic Power Reserve" never count as a name.
- **The AI's confidence is not used.** It was wrong with high confidence too often (see Evidence).
- **A failure changes nothing.** If Google is down or the cap is reached, the scan answers with its first reading.
- **1,000 searches a month.** That is Google's free allowance. After it, a search costs $0.0035. We record $0.0035 for every search, so spending is never undercounted. A failed search does not use up the allowance.
- **Cost.** A scan costs one or two AI reads plus one search. Two reads cost about $0.0082.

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

The whole flow on 205 studied photos of listed watches (`tools/scan-lab/lookup-lab.ts`):

| | First read only | With the search |
|---|---|---|
| Right | 193 | 195 |
| Right with at most one tap | 195 | 198 |
| Sure and wrong | 5 | 3 |

- 3 names were fixed (Navihawk, Shark, Computron) and 1 was broken: a Casio Pro Trek became "PRG60 Triple Sensor", which is not on our list.
- The search and second read took 5.1 s at the median.
- These photos flatter the search. Most are public, and Google found a full or partial copy for 172 of 217. A collector's own new photo has no copy online. That case is not measured.
- Pages that hold the photo are listed apart from lookalikes. Mixed together, a Seiko 11A Indicator was named in 1 of 4 replays. Apart, and with "indicator" allowed as a name, in 4 of 4.

The confirm step, replayed on 216 saved photos (205 of listed watches):

| | Always read twice | Confirm when the pages agree |
|---|---|---|
| Right | 195 | 196 |
| Right with at most one tap | 198 | 199 |
| Second read skipped | 0% | 31% |

No photo that was right became wrong. A skipped read saves about 4 s. Averaged over all scans, the saving is about 2.4 s, estimated from saved timings and not measured live.

## Consequences

- About two scans in three still wait for a second AI read, about 7.7 to 7.9 s in all. The 5 s target is not met for them.
- The photo goes to Google. The privacy policy and the App Store privacy label must say so before a production key is set.
- Confidently wrong names are caught only when Google's pages contradict them. A name that a page happens to contain can still be wrong.
