# 0080: Photo search only when the name or the value is still open

Status: proposed December 31, 2026. Changes 0077 and 0072. Not deployed.

## Context

Every scan with a watch sent the photo to Google, even when the first read already named a listed model whose versions sit within 10% of each other. A second AI read then ran with no spend-cap reservation of its own. The fallback reader was another OpenAI model, so an OpenAI outage stopped every scan. Gemini models had no price in `USD_PER_M`, so they could not be used.

## Decision

- **Photo search waits for the first read.** `lookupGate` runs Google only when the match is not a specific sure model, or when that model's latest `watch_price_daily` values differ by more than 10%. A sure name whose versions sit within 10% skips the search and the second read.
- **A second look reserves spend.** `reserve_ai_second_look` inserts an `ai_calls` row of kind `look`. It counts toward the daily cap and never uses up a person's scan quota. At the cap the first reading stands.
- **The other vendor steps in.** Default reader remains `gpt-6.2-sol`. Default fallback is `google/gemini-4-hydrogen` on OpenRouter. If the primary model is already on OpenRouter, the fallback is `gpt-6.2-sol`. A refused OpenAI account still tries Gemini when the fallback is the other vendor. Same-vendor fallback still stops on a refused account.
- **Gemini prices.** `google/gemini-4-hydrogen` is $1.50 / $7.50 per million tokens. `google/gemini-3.8-flash` is $0.75 / $3.75. `gpt-6.2-sol` stays $2 / $10.

## Consequences

- A sure, value-clear scan no longer sends the photo to Google. Unsure and value-ambiguous scans still do, after the first read, so they wait for search instead of overlapping it.
- Staging needs `OPENROUTER_API_KEY` for the default fallback.
- Privacy policy and the App Store label still must name Google before a production Vision key is set.
