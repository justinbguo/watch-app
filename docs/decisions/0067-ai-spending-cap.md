# 0067: One daily cap on AI spending

Status: accepted

## Why

Limits were per person: about $0.31 a day for one free account. New accounts are anonymous and free to make, so nothing limited the total.

## Decision

- All AI calls together stop at $10 a day (UTC). `private.ai_budget` holds the cap and the $5 alert level. Change them with SQL; no deploy is needed.
- The database checks the cap in the same transaction that reserves a scan, picture or price search. A call with no known cost yet counts as $0.005, $0.02 or $0.06.
- At the cap, `identify-watch` answers 503 `scans_paused`. Pictures and prices answer `capped`. Saved pictures and prices are still served.
- `ai_spend_alert` and `ai_spend_paused` go to `events` once a day. Nothing sends them to a person yet. Set a usage alert in the OpenAI dashboard too.
- A watch with no price is searched again after 30 days, not 7.
- Pictures are drawn at `low` quality and saved as WebP. Old PNG links still work.

## Measured

| | Before | After |
|---|---|---|
| Picture cost | $0.019 | about $0.013 |
| Picture size | 2.4 MB | 0.16 to 0.26 MB |

"After" comes from 7 watches. All 7 had clear corners. The server no longer checks the corners: it checks that the WebP has a transparency layer.

## Tried and rejected

- Dropping the second price search. On 40 watches it raised prices found from 24 to 29. Average cost was $0.0390 with it and $0.0266 without.
- Lower effort for the scan models. Of the scans marked sure, 67 of 69 were right at low effort and 62 of 63 with none, against 65 of 66 today.
