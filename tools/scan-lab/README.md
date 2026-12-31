# Scan lab

Tools that measure the watch scan on labeled photos. They run the server's own code from `supabase/functions/_shared/scan`, so change the scan there, not here. None of this ships in the app.

- `bench.ts read <set> <model> [idea]` saves one model's answers. It costs about $0.006 a photo. An idea changes the request, so it can be tested before the server changes. `--reader google/gemini-4-hydrogen` picks another reader. `--max-side 1024 --quality 0.78` re-encodes the JPEG first.
- `bench.ts score <set> <model> [idea]` scores saved answers. No network. `--prices <file>` adds the share of picks whose value is more than 10% off the true reference.
- `bench.ts compare labels,fresh,held,practice <model> <model>:<idea>` scores readers side by side, on the photos they all answered.
- `misses.ts [model]` lists every wrong name, version guess, dial color and metal.
- `price-lab.ts` loads eBay listings for every studied watch into memory and compares the rules in `price-ways.ts`. Nothing is stored. One load takes about 900 of our 5,000 daily eBay calls, which production shares.
- `calls-lab.ts` counts the eBay calls each order of searches needs, and scores the prices each one gives. One run took 377 calls.
- `color-lab.ts` prices the same eBay answers with an older copy of the scan code and with this one.
- `final.ts --studied` prices the studied photos with the finished code, from saved AI answers. It costs eBay calls and no AI money. Run it before the sealed photos.
- `final.ts --open-the-sealed-set` scores the sealed photos once, against the marks in `data/eval/RULES.md`. It shows nothing until every photo has an answer. If the AI or eBay goes down, run it again to ask only the photos that are left.

The command for each tool is at the top of its file. Keys come from `.env` at the root of the repo. Production counts only its own eBay calls, so once the app is live, use a second eBay keyset here if eBay gives us one. `deno task test` checks the scoring rules, not accuracy.

`known.ts` turns the stored watches into models and references. `score.ts` finds the right answer for a label. `phone/` makes the app's own crops and dial text on a Mac. Run `phone/run.sh`.

Photos, answers and the database stay in `data/`, which git ignores. Every studied photo has been used for tuning, so judge a change on new ones. The Timepiecepedia data has unclear rights. Use it for local testing only.

## Local commands (eval photos stay on the Mac that holds `data/`)

```bash
cd tools/scan-lab
deno task test

# Default reader on the labeled phone crops
deno run --env-file=../../.env --allow-env --allow-read --allow-write=data --allow-net=api.openai.com,openrouter.ai \
  bench.ts read labels gpt-6.2-sol

# Gemini reader
deno run --env-file=../../.env --allow-env --allow-read --allow-write=data --allow-net=api.openai.com,openrouter.ai \
  bench.ts read labels gpt-6.2-sol --reader google/gemini-4-hydrogen

# Smaller upload, same reader. Needs sips (macOS) or magick.
deno run --env-file=../../.env --allow-env --allow-read --allow-write=data,/tmp --allow-run=sips,magick --allow-net=api.openai.com,openrouter.ai \
  bench.ts read labels gpt-6.2-sol --max-side 1024 --quality 0.78

# Score saved answers, including price-relevant error
deno run --allow-read --allow-write=data bench.ts score labels gpt-6.2-sol --prices data/eval/reference-prices.json
```

`reference-prices.json` is a map of reference to USD, for example `{ "124060": 10850, "126610LN": 12800 }`. Fixture prices for the unit tests live in `fixtures/price-error.json`.
