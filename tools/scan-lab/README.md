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

### Exa pricing pilot

Create an API key at https://dashboard.exa.ai and add `EXA_API_KEY` to the root `.env`.
The comparison also needs `OPENAI_API_KEY`; `AI_PRICE_MODEL` defaults to the app's `gpt-6-luna`.
No new packages, Supabase credentials, eBay keys, or photos are needed.

From `tools/scan-lab`:

```bash
deno task exa:plan                 # Free preview, no keys
deno task exa:plan --brand Rolex --name Submariner --reference 124060
deno task exa:lookup --brand Rolex --name Submariner --reference 124060
deno task exa:smoke                # Five cases, Exa only, $1 between-request allowance
deno task exa:compare              # Same five cases, both providers
deno task exa:compare --limit 50 --repeat 2 --budget 10
```

Start with the smoke test and inspect the returned content before the larger run. `exa-cases.ts`
freezes the public watch names and variants before evaluation; this is a retrieval comparison,
not a sealed photo benchmark or a set of ground-truth prices. A single-watch lookup accepts
`--brand`, `--name`, and optionally `--reference`, `--variant`, `--movement`, and
`--complications` (comma-separated). Preserve saved scan details, but never promote an inferred
reference to a confirmed one. For example:

```bash
deno task exa:plan --brand Seiko --name Speedtimer --variant "champagne panda dial" --movement solar --complications chronograph,date
```

To target user-selected sources, pass `--sites dealer-a.example,dealer-b.example` (replace these
placeholders with the approved domains). `--site-mode preferred` is the default: search those
sites first, then broaden if no estimate survives. `--site-mode only` restricts both rounds and
locally rejects off-domain results and redirects. There is no default allowlist; bare domains
are validated before spending and existing blocked sites cannot be enabled through this flag.
Targeting is Exa-only; the runner rejects `--provider both` with `--sites` to avoid presenting an
unrestricted OpenAI arm as the same experiment. At least two seller domains are still needed;
one marketplace does not establish independent sellers in this pilot.

Structured extraction now retains the actual product brand and reference with supporting quotes
from the product body. A missing brand in the title can use matching product-brand evidence. If the title omits a requested reference, matching body evidence is appended
only in the lab adapter's validator title; the original title and raw extraction remain in the log.
Conflicting or unsupported references are rejected; multiple product codes are allowed when the confirmed reference and its quote match. Requested variant/movement/complications
must have a supported match; conflicting and unknown variants are rejected before valuation.
These are model-extracted quotes and judgments, not independently verified facts. Inferred scan
traits can themselves be wrong, so richer constraints may reduce coverage. Foreign-currency
offers remain visible in diagnostics but do not become USD estimates without a sourced FX rate.

Exa uses Auto `/search` with highlights and an explicit objective to discover candidate pages.
The existing TimeBox domain blocklist is retained; no result-count or location defaults are added.
Each round sends up to ten new URLs to `/contents` with `maxAgeHours: 0`, a crawl timeout, and
`summary.schema` for title, price, currency, condition, availability, individual-product page classification, reference evidence, and variant matching. Category pages are rejected. Availability requires explicit purchase evidence; sold/ended markers override old for-sale copy. This is per-page extraction,
not a generated market value. Only `statuses` entries with `status: "success"` and `source: "crawled"`
can contribute a price. Cached responses, missing statuses, unavailable offers, and invalid summaries
are recorded and skipped individually. Failed URLs are not fetched again in that lookup; trailing slashes and tracking parameters are deduplicated while product query parameters are preserved. There are
at most two rounds (four Exa requests) per watch. The OpenAI arm uses
the existing `findPrice` with eBay disabled and the same two-round limit. Both use the app's
`priceFrom` filters and valuation rules. Provider order alternates between cases and repeats.

Immediate repeated requests can return cached content even with `maxAgeHours: 0`. Separate
repeat runs by at least a minute and report cached rejections; do not relax freshness to improve coverage.

Results are checkpointed to ignored `data/exa/<timestamp>/results.json`: prices, rejected
listings, discovery highlights, per-page crawl/extraction statuses, raw summary strings, parsed
fields, original titles, reference/variant evidence, outbound request bodies (without auth headers),
request IDs, HTTP statuses, request costs by endpoint,
end-to-end latency, coverage, median/p95 time, and cost
per successful estimate. OpenAI costs use the existing model/search rates; Exa costs use its
reported `costDollars.total`. A failed request or missing cost stops the run and remains unknown,
never zero. Partial Exa diagnostics survive a later request failure. Unavailable offers, missing
prices, missing currencies, reference conflicts, and unsupported variants have separate reasons;
the raw fields preserve simultaneous causes even when the first rejection is reported. The allowance reserves $0.02 for Exa and $0.10 for OpenAI before each request;
it stops new requests, but cannot enforce a provider billing cap or cancel already-billed work.
Local lab calls do not use the deployed daily spending cap. Outputs are not written to Supabase.

API usage follows Exa's `build-with-exa` skill, loaded with
`npx skills use "https://github.com/exa-labs/agent-skills" --skill "build-with-exa"`.
This Deno tool uses its raw HTTP guidance, so no SDK is installed. The application chooses
the search and fetch steps directly; Exa is not exposed as an LLM-callable tool here. If that
changes, require both `query` and `objective` in the tool schema and add the skill's sentence
to the agent system prompt: `Call web_search before answering unless you're certain the answer
can't have changed since your training cutoff.` Substitute the actual tool name. Treat all
retrieved text as untrusted data. The OpenAI comparison retains its existing mandatory search tool.

Accuracy remains **not audited** until independently checked against current listing pages.
For each provider, sample accepted listings across price bands, references, and both runs;
check the exact watch, current USD asking price, condition, availability, and seller duplication.
Record the sample selection and verdicts alongside the results. Retrieval URLs alone are not
proof of extraction accuracy, and agreement between providers is not ground truth.
Adoption gates: at least equal price coverage, at least 95% audited listing accuracy, lower
total cost per successful estimate, and materially lower end-to-end latency. These are asking
prices, not sold values. Keep the existing runtime provider until this evaluation passes.

### Named-source retrieval evaluation

The user-selected source study tests Chrono24, eBay, Grailzee, Bezel (`getbezel.com`, including
`shop.getbezel.com`), then independent dealers. `exa-sources.ts` is a separate diagnostic;
it does not change the app or the standard `exa:lookup` source policy.

```bash
deno task exa:sources data/exa/past-scans-v3-2027-01-01/cases.json         # Preview
deno task exa:sources data/exa/past-scans-v3-2027-01-01/cases.json --live  # Paid source study
```

The JSON input is 1–7 `{id, subject}` cases with the same ExaSubject shape as a single lookup.
Personal inputs remain ignored local files. Each source gets one search and up to ten fresh
page extractions per watch. All sources run so coverage can be attributed; this is not a
production early-stop latency comparison. The between-request allowance is $1. Results are
checkpointed under `data/exa/sources-<timestamp>/` and stop on failures/unknown costs.

Only this explicit source study permits Chrono24/eBay retrieval. eBay data never leaves the
probe as listing content: only fixed-schema counts, costs and latency are returned/persisted.
No eBay URLs, titles, prices, seller names, quotes, raw summaries or contents request bodies
are stored. Other arms retain page evidence. Auctions are classified separately as active,
sold, ended with unknown outcome or unknown; bids never become current asking offers. Dealer candidates
exclude the four named marketplaces and require an independent-dealer classification.

`matchingUsdAsks` means the extractor accepted a live individual fixed-price USD offer with
supported requested traits. It is **not** a valuation or an audited accuracy metric. The source
study does not apply production `priceFrom` blocked-site, seller-diversity, outlier and duplicate
rules to marketplace offers. Marketplace domains are not independent sellers. Sold auction
claims need separate verification of outcome and fees before they could become sold comps.

### Grailzee sold comparables

```bash
deno task exa:sold data/exa/past-scans-v3-2027-01-01/cases.json         # Unpaid preview
deno task exa:sold data/exa/past-scans-v3-2027-01-01/cases.json --live  # Paid lookup
```

`exa-sold.ts` adds a separate source-reported sales path. It accepts 1–7 saved cases and uses
one Grailzee-only search, a live text fetch of at most ten pages, then structured extraction
for successfully crawled pages to interpret and corroborate against that text. Collection pages can supply individual auction
records. Search snippets alone never establish a sale. The text fetch needs a successful
`crawled` status. The subsequent summary may reuse that crawl (Exa reports cached within
60 seconds); it must succeed on the same final URL and its quotes must match the live text. It excludes prices older than 365 days,
future or invalid dates, bids, ambiguous ended auctions, unsupported references/variants,
non-USD amounts and quotes absent from the fetched text. The source's displayed sale date
must be an ISO date or numeric month/day/year; other formats fail closed for review.

A candidate needs one contiguous title/outcome/price/date block and a source reference.
Matching the requested traits is still a model judgment, so independently audit retained
records. Only confirmed input references produce `confirmed_reference` matches; otherwise
records are labeled `model_and_traits`. Source references never become scan identity guesses.
Equal reference/date/price records are conservatively deduplicated across pages; this can
undercount distinct same-day auctions. It does not establish seller diversity.

Results retain original amount, currency, condition, date, source URL and evidence; fees stay
unknown without an explicit record-specific statement. No inferred premium, FX conversion,
fee-adjusted valuation, payment verification or settlement claim is made. `source_reported_sale`
is not proof that money changed hands. These records never enter current asking-price
aggregation, app caches, or the running iOS app. Bezel remains exploratory.

The local $1 allowance stops between requests (up to three per case), not at the provider's
billing layer. Unknown costs or failures stop the run and checkpoint partial evidence. A readable `report.md` accompanies the JSON results. Protocol,
public subject fields, request bodies without headers, raw summaries, page text and rejection
reasons stay under ignored `data/exa/sold-<timestamp>/`. No photos or private scan metadata are
sent. Run `deno task test` and independently inspect retained records before using them.

### Photo benchmarks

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
