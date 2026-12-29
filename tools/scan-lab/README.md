# Scan lab

Prototype for the watch scan. A photo gives a brand and model, a value, and a picture. It runs on your Mac only and is not part of the iOS app.

1. `cd tools/scan-lab`
2. Copy `.env.example` to `.env` and add `OPENAI_API_KEY`. Without a key you can search and save watches, but no photo is read.
3. `deno task start`, then open http://localhost:8787

`deno task test` checks the rules. It does not measure accuracy.

## How it works

The lab runs the server's own code from `supabase/functions/_shared/scan`: `read.ts` reads the photo, `match.ts` picks the model, `artwork.ts` makes the picture, and `models.ts` is the model list. Change the scan there, not here.

1. The AI reads brand, model, dial, metal, bezel and possible references. It never gives a price.
2. Code turns that into one of four results: one model, a choice of 2 or 3, a model we don't list, or unknown.
3. After a new scan or a choice, the lab fetches the picture and the value in the background. Opening an old scan never costs anything.

- `known.ts`: maps the stored watches to models. Brands outside `models.ts` get their models from the dataset. Watches that fit no model are left out.
- `scan.ts`: what a scan stands for. A saved answer beats a pick, and a pick beats the scan.
- `model-check.ts`: searches the web once for a model we don't list. The result waits for review on the page. Nothing is added by itself.
- `find-price.ts` and `price.ts`: OpenAI searches for listings, then code checks them. A value needs 3 listings from at least 2 sellers, with one vote per seller. It is for the model in that metal until a reference is chosen. These are asking prices, not sold prices. They are kept for 7 days. eBay, WatchCharts and Reddit are not used.
- Pictures: one per look (model, dial, metal, bezel type, bezel color, strap), kept in `data/artwork`. An app cutout is used for free when model, dial, metal and bezel color all match.
- `db.ts` and `ref.ts`: storage and reference spellings.
- `setup.ts`: fills an empty database from the app's 28 watches and `data/timepiecepedia.csv`, if present.

Saving needs only a brand and model. A reference also links the photo to a stored watch when just one fits. A stored watch is `listed` (from a dataset), `provisional` (one scan) or `confirmed` (a second, different photo).

## Add pictures in bulk

Put JPEG or PNG files in a folder with a `pictures.csv` that has the columns `file,brand,model,reference,dial`. Then run:

`deno task import-pictures <folder> <owner-permission|licensed|unverified> "<source>"`

Pictures that could be more than one watch are skipped and listed.

## Limits

Photos, results and the database stay in `data/`, which git ignores. With a key set, each photo is also sent to OpenAI.

The 28 starting pictures are app renders, some AI-generated. They are not proof that a match is correct.

The Timepiecepedia data has unclear rights. Use it for local testing only.

## Measure it

`deno task eval <name> <model> <dev|holdout|all|fresh|held> [runs]` reads the labeled photos in `data/eval` and scores them. It costs money. Answers go to `data/eval/<name>.jsonl`, and a rerun skips finished photos. `dev` and `holdout` have both been used for tuning, as have `fresh` and `held`, so judge the next change on new photos, following `data/eval/RULES.md`.

`deno task replay data/eval/<name>.jsonl` scores saved answers again with no network. Answers saved before bezel color was read count as unknown, and the replay says how many.

December 28, 2026, replay of first looks saved by the old scan. These photos were used for tuning, and the old prompt did not ask for dial text, so treat the numbers as a rough signal.

| Saved answers | Scans | Brand right | Model right | Right or in the choices | Said sure | Sure and right |
|---|---|---|---|---|---|---|
| gpt-6-luna, 25 photos | 50 | 50 | 40 | 40 | 46 | 40 of 46 |
| gpt-4.1-mini, 49 photos | 98 | 96 | 70 | 82 | 80 | 70 of 80 |
| gpt-6.2-sol, 49 photos | 98 | 98 | 90 | 90 | 94 | 90 of 94 |

The new prompt, the picture and the model web check have not run against OpenAI yet.

## Compare readers and price rules

- `bench.ts read <set> <model> [idea]` saves one model's answers, and `bench.ts compare labels,fresh,held,practice <model> <model>:<idea>` scores them side by side. Reading costs money.
- `price-lab.ts` loads eBay listings for every studied watch into memory and compares the rules in `price-ways.ts`. Nothing is stored. One load takes about 900 of our 5,000 daily eBay calls, which production shares.
- `final.ts` scores the sealed photos once, against the marks in `data/eval/RULES.md`. It refuses to run twice.
