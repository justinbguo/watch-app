# 0095: Evaluate Exa in the local pricing lab

Status: accepted for a local pilot, January 1, 2027. Runtime adoption is undecided.

The existing web-pricing fallback had slow lookups and missed its listing-page accuracy
target (0066). Evaluate Exa Auto search plus live per-page offer extraction against
the existing OpenAI `findPrice` path. Both arms use the same production `priceFrom` rules;
the lab omits eBay and shared caches to isolate the web fallback.

`tools/scan-lab/exa-lab.ts` starts with an unpaid preview, then a small smoke run. Public watch
cases are fixed in `exa-cases.ts`, with a larger repeated comparison available after the smoke
run. Only public watch identity and appearance details go to the providers; the Exa pilot also preserves variant, movement and complications when supplied. API keys stay
in the ignored root `.env`. No dependencies, runtime vendor settings, schema, iOS screens, or
production data change. The lab does not write `ai_calls`; costs and evidence stay in ignored
local result files, separate from the deployed daily budget.

API shapes follow Exa's `build-with-exa` skill (version 0.3.0, loaded January 1, 2027), using
its raw HTTP path with Deno's existing `fetch`. Search uses `highlights: true` and `objective`;
the existing approved domain blocklist remains. It finds URLs rather than generating a price.
`/contents` then extracts each offer through top-level `summary.schema`, with `maxAgeHours: 0`
and a crawl timeout. Accept only successful statuses whose `source` is `crawled`: `/search`
cannot establish live freshness, and even a requested live fetch can yield cached content.
Record per-URL failures, missing statuses, invalid summaries and unavailable offers. Skip them
without discarding valid neighboring pages. Do not refetch the same failed URL in one lookup.
Require an individual product page classification and explicit current purchase evidence;
category pages and unknown page types cannot contribute offers. Sold/ended markers override
historical for-sale copy. These model-extracted fields still need independent verification.
Each watch gets at most two search/fetch rounds; a custom lookup uses `exa:lookup --brand ...
--name ... --reference ...`. Application code orchestrates these calls, not an LLM tool loop.

The runner checkpoints results after each lookup, alternates provider order, and records
coverage, end-to-end latency, cost, and evidence. It stops on request failures or unknown costs.
Its allowance stops between requests and is not a provider-enforced billing cap. Exa's reported
cost and OpenAI's existing local rate calculation are labeled separately by provider.

Page retrieval and structured output are not proof of a correct price. Independently audit
accepted listings before claiming accuracy. Adopt only with at least equal coverage, at least
95% audited listing accuracy, lower cost per successful estimate, and materially better latency.
A licensed sold-comp source is still needed for production-grade market valuations.

Verification: `cd tools/scan-lab && deno task test`, then `deno task exa:plan`. Live validation
requires local credentials and is recorded separately; mocked tests do not establish API
compatibility or listing quality. Commands and audit instructions live in the scan-lab README.

The initial credentialed five-watch smoke run produced three estimates, a 5.8-second median,
and $0.096 total reported Exa cost. The same five-watch OpenAI fallback run produced three
estimates, a 23.2-second median, and $0.2483 estimated cost. These are exploratory, sequential
runs, not an accuracy benchmark. The Exa Rolex case was affected by a preceding immediate
lookup returning cached pages on repeat; its first lookup had succeeded. Inspection also found
a category page accepted as a listing and a Ming offer accepted despite a sold-out page.
The pilot now explicitly rejects category pages and strengthens availability extraction;
the original results are retained separately from validation after those changes. Do not adopt
based on this small run or interpret equal output counts as equal accuracy.

The five-case validation after stricter extraction returned three estimates with an 8.8-second
median and $0.106 total reported cost. Both providers priced Rolex, Timex and Cartier, and
abstained on Seiko and Ming. This validates the local integration, not the adoption gates.

A separate January 1 run used all seven distinct saved personal watches (eight scan records,
deduplicating T80). Checked model names and saved metal/color isolated pricing; only the JLC
label supplied a confirmed reference. Exa priced 2/7 versus 5/7 for the existing web fallback,
with median 7.1s versus 22.1s and total cost $0.146 versus an estimated $0.2626. Cost per returned
estimate favored the fallback: $0.073 versus $0.0525. Every retained Exa offer was checked:
12 offers, eight with independently corroborated price/availability and four unverified.
Those eight still included different movements, complications and dial/bezel variants; source
price agreement does not establish the value of the scanned watch. No exact valuation accuracy
rate is claimed. The two returned Exa estimates remain unvalidated for the exact personal watches.
Preserve richer scan details and validate page references before expanding. Evidence and the
prewritten protocol stay in ignored `data/exa/past-scans-2027-01-01/`. Runtime adoption remains
undecided; this run does not pass the coverage or listing-audit gates.

References checked January 1, 2027:
- https://exa.ai/docs/reference/search
- https://exa.ai/docs/search/quickstart
- https://exa.ai/docs/admin/pricing
- https://github.com/exa-labs/agent-skills
- https://exa.ai/docs/reference/get-contents

## Integration revision after the personal-scan audit

The local Exa subject now preserves variant, movement and complications. Extraction reports
match/conflict/unknown with supporting product text and rejects conflicts or missing support
before the shared valuation rules. Guessed references remain excluded. A requested reference
may come from the individual product's body with a matching extracted reference and quote;
multiple product codes are allowed when the confirmed reference is among them. A brand
omitted from the title may likewise use matching product-brand evidence;
the adapter appends it to the shared validator's input title while preserving the original title.
No deployed matching code is changed. This evidence remains model-extracted and needs audit.

The user may select domains with `--sites` and `--site-mode preferred|only`. Preferred mode
uses a targeted first search and an unrestricted fallback within the existing two-round budget;
only mode enforces the chosen domains on searches and returned/redirected URLs. No new
allowlist is assumed. Existing blocked sources remain blocked. Seller diversity still uses
seller domains, so several listings on one marketplace are not counted as independent sellers.
The current OpenAI runner does not implement these controls, and mixed-provider targeted runs
are rejected. Targeting must be evaluated separately for coverage, quality, cost and latency.

Logs now include outbound bodies without headers, request IDs/statuses, raw summaries,
parsed fields and distinct availability/price/currency/reference/variant rejection reasons.
Partial results survive failed later requests. URL deduplication handles trailing slashes and
tracking parameters. USD-only valuation remains: no unsourced exchange rates or FX vendor
were added. This revision adds no runtime integration, schema or deployment.

Final local validation of this revision passes 30 scan-lab tests. The seven personal watches
now produce one estimate (HydroConquest, $1,600 from three new-watch offers) at $0.161 total
Exa cost and 9.6 s median. The JLC body-reference offer now survives, but one offer is not enough
to estimate. Every retained offer was inspected: three displayed asking prices corroborated,
one unverified; exact scanned-watch valuation remains unvalidated. Stricter trait constraints
reduce broad-match coverage; this is not an accuracy improvement claim. An earlier revision
cost $0.171 and produced no estimates, exposing title-brand and multi-code reference cases.
Evidence is in ignored `data/exa/past-scans-v3-2027-01-01/` and the separate v2 directory.
No site list has been supplied, so site targeting has mocked verification but no live comparison.

## User-selected source study

On January 1 the user selected Chrono24, eBay, Grailzee, Bezel, then independent dealers.
`exa-sources.ts` evaluates those five arms on up to seven saved cases, with one search and at
most ten live extractions per source/case under a $1 between-request allowance. Explicit
research-domain arguments permit Chrono24/eBay in this diagnostic only; the normal pilot and
production blocklists stay intact. eBay listing content stays in memory and the probe returns
only aggregate counts/cost/latency, preserving the retention rule in 0074.

The source metric is extractor-supported current fixed-price USD offers, not a valuation;
production priceFrom seller diversity and other aggregation rules are not bypassed to generate
an estimate. Auction types remain separate, and no bid/unsold result enters the asking-offer
count. Dealer search excludes the named marketplaces and requires a dealer classification.
All arms run for source attribution, so measured total latency is not a proposed early-stop
scan latency. Local logs for other sources remain available for independent page audits.

The named-source run completed all 35 checks for $0.561. Exa extracted candidate fixed-price
USD offers for 4/7 watches on Chrono24 (four offers), 2/7 on eBay (four), and 2/7 from dealers
(three); Grailzee and Bezel yielded none under these single-search checks. This is retrieval
coverage, not valuation coverage. All seven non-eBay candidates were inspected; one Speedtimer
dial match remains unproven, two displayed FX conversions varied slightly, and the JLC is
cross-listed by the same dealer. eBay evidence is aggregate-only and was not independently
audited. The source runner now uses ended_unknown for ambiguous ended auctions; the saved
run's old ended_unsold values are unverified extractor labels, not established outcomes.
Tests: 36 pass. Evidence: ignored `data/exa/sources-2027-01-01T17-56-13.643Z/`.


## Grailzee source-reported sales

The user approved implementing a separate sold-comparable test after confirming that Grailzee
publishes explicit Sold for records on completed-auction and collection pages. `exa-sold.ts`
searches only Grailzee, fetches live text, then extracts individual records from product or
collection pages to corroborate against that text. The text fetch must be a successful crawl;
the subsequent summary can reuse that crawl (reported as cached within 60 seconds) but must
succeed on the same Grailzee URL with all accepted quotes present in the live text. This avoids treating an LLM-generated summary or a cached search excerpt
as sufficient price evidence. The API calls follow build-with-exa: summary and text are separate
contents requests; the app controls calls directly, so no LLM search-tool prompt is introduced.

Acceptance requires explicit sold status, one record's title/price/date evidence, a source
reference, supported identity/traits, USD and a valid sale date within 365 days. Bid to, reserve
not met, ambiguous ended auctions, mismatches, invented evidence, future/stale dates and possible
duplicates are rejected. Records with equal reference/date/price are conservatively deduplicated;
this may undercount distinct same-day lots and does not prove seller diversity. Numeric source
dates are parsed as month/day/year; unsupported formats are retained as rejected diagnostics.

Unknown fee treatment remains unknown; no current fee schedule is applied retrospectively.
Source-reported sales remain unverified for settlement, and model trait matching still needs an
independent audit. Subjects without a confirmed input reference are explicitly model-and-traits
matches. No aggregate valuation, production integration, eBay persistence, schema or UI change
is introduced. Bezel is not added as a sold-price provider without accessible amounts.

The runner accepts up to seven saved cases, makes at most three requests per case, uses the
existing $1 between-request allowance, and stops on request/unknown-cost failures with partial
logs preserved. Only allowlisted public identity fields leave the lab. See the scan-lab README
for `exa:sold` preview/live commands and evidence locations.


Validation: 48 scan-lab tests pass, including 12 sold-path tests; both unpaid plans and the
new-file format/diff checks pass. The final seven-watch live run fetched 57/70 pages live,
returned no accepted sold comparables, and cost $0.173. Of 39 extracted records, 38 had ended
with an unknown outcome and one had an unknown outcome; the remaining 18 live pages supplied
no relevant records. Evidence: ignored `data/exa/sold-2027-01-01T18-07-53.620Z/`.
This establishes API compatibility and conservative abstention, not positive live sale
extraction or valuation accuracy. Grailzee publicly advertises sold results, but these fetched
pages did not expose usable amounts/dates. Runtime adoption remains unapproved.

Two earlier diagnostic runs cost $0.183 and $0.119 (total including final run: $0.475). The first
exposed Exa's within-60-second cached second fetch. The implementation now fetches live text
first and treats summary output only as a proposed interpretation of that text. The second
run overlapped cached pages from the first and is not the final retrieval-coverage benchmark.
