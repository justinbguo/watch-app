# 0065: Model-first watch scan

## Status

Accepted December 28, 2026 (TB-19). Replaces the exact-reference scan.

## Decision

A scan answers with brand and model. The reference is an optional refinement, and nobody has to fill it in. The watch shown is TimeBox's own generated picture.

1. On the phone, for free: crop to the reticle, read dial text, and stop blurry or glary photos before a paid call.
2. Two AI models read the same photo at the same time, each as strict JSON. Neither returns a price or sees the other's answer.
3. Code maps each reading to one canonical model. The AI's reference guesses are votes for a model, not answers.
4. The result is `sure`, `choose`, `unlisted` or `unknown`. Code decides which (`_shared/scan/agree.ts`). It is `sure` only when both readings name the same model. If they differ, or only one names a model, the person picks. The AI's own confidence is not used, because in our tests it was wrong too often.
5. The estimate comes from `watch_price_daily`, narrowed by case metal and dial color. No price is shown when none is known.
6. One picture is generated per look (model, dial, metal, bezel type, bezel color, strap) and reused. It is a separate request, so the answer never waits for it. Bezel color is in the key because a blue-and-red GMT and a blue-and-black GMT otherwise share one picture: black with one other color is stored as the other color, and any other mix as `multicolor`.

The contract is `supabase/functions/_shared/scan/types.ts`. The server and the scan lab run the same code in that folder.

The readers are OpenAI `gpt-6.1-terra` and `gpt-6-luna`. `AI_SCAN_MODEL` and `AI_SCAN_SECOND_MODEL` change them, and they must differ. When one fails, the other's answer is offered as a question, never as `sure`.

## Why

Measured December 28, 2026 on 84 labeled photos, with the app's own crop and dial text, one run each:

| | said sure | sure and right | cost |
|---|---|---|---|
| `gpt-6-luna` alone, strict labels | 80 | 65 | $0.0005 |
| both agree, strict labels | 66 | 60 | $0.0042 |
| both agree, labels checked | 66 | 65 | $0.0042 |

"Checked" corrects labels that were too broad, such as Seamaster for a Ploprof. Each correction and its source is in the lab's `data/eval/checked.json`.

- Asking only about uncertain scans would miss the worst errors, because a single model is often sure and wrong.
- Dial text reported by the AI is not evidence. `gpt-6-luna` "read" DATEJUST on an Air-King and Seamaster on a Flightmaster.
- Both models called a Citizen Navihawk a Skyhawk. Agreement does not catch two models that share a mistake.

## Limits

- 65 of 66 is not proof of 95%. The photos were used to tune the model list, and a sample this small fits a true rate as low as about 92%.
- The 99.95% goal applies to watches saved after the person confirms, not to one photo. Showing it takes about 6,000 confirmed scans with no error.
- A scan costs about 8 times the spec's $0.0005.
- A picture costs more than a scan. Reuse is what keeps it cheap.

## Later (V2)

Dial embeddings in pgvector, a contact sheet that ranks close references, caseback text, and opt-in learning from confirmed scans. None of it is built. `optional_candidate_refs`, `KnownReference` and confirmed scans are what it will use.
