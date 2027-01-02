# 0108 — A continuous scan reveal and a separate price search

Date: 2027-01-02

Status: Accepted — six-screen mockups approved before implementation

The scan's reading, reveal and pending-price pages felt disconnected and plain. Keep the Gallery palette and typography, but make the collector's photographs and the identified watch carry the whole sequence: **Read → Reveal → Find price → Price result → Ownership → Saved**. The approved exploration lives in `docs/design-explorations/scan-atelier/`.

## Presentation and state

- Reading shows the real front/caseback pair, a subtle optical pass and one activity status. The photo labels mean captured, not authenticated. Cancel remains available; a response advances immediately.
- Reveal gives the complete watch breathing room, equal-weight maker/model and a short story immediately beneath the name. Observed traits and Why this match remain available. An unconfirmed reference is still explicitly unconfirmed.
- `AddWatchStage.pricing` is a dedicated pending screen, entered only after the explicit paid Find the price action. Abstract listing cards contain no invented prices, sources or counts. A resolved cache skips this screen immediately; there is no minimum display time.
- A real result shows the estimate once, without rolling through fabricated intermediate amounts. Continue opens ownership. Save to collection exists on ownership, after optional purchase price, condition, box/papers and story.
- A cancelled lookup returns to the identified watch and offers Try price again / Continue without a price. Cancellation stops client polling and ignores late answers; it cannot revoke server work already accepted. Failure or insufficient evidence offers the same explicit unpriced route. Saving without a price does not persist an outstanding pricing ticket or silently restart it.
- Saved appears only after persistence succeeds. It carries the same watch, a small success mark, and the real collection total when the existing privacy rules permit it. Missing valuations never become zero. Manual entry keeps its existing Add another by hand action.

`ScanExperienceViews.swift` owns the shared studio light, paired photos, pending-price view and watch continuity. Existing AppTheme springs own transitions. Decorative movement stops in the background and under Reduce Motion; the latter also disables spatial watch travel. Scrolling remains available for small phones and large text, clipped below the status bar. Condition and Box/Papers stack at accessibility sizes, preserving whole-word controls. Price-page details keep clearance above the pinned Continue action. Image-readiness, paid access, source evidence, integer-cent money and Free collection limits are unchanged.

## Returning a story with identification

Decision 0104 established inline placement but depended entirely on populated `watch_models.fun_fact`. The identification reader now requests one short, reliable model-family fact in its existing structured response. **Originally no additional AI request or vendor was introduced. Decision 0109 adds a shared cache and one bounded, cost-capped text fallback when identification omits the fact.** Existing AI cost logging accounts for the added output tokens. This is generated fallback content, not independently researched evidence or an authenticity assessment.

Server-curated `watch_models.fun_fact` takes priority. The fallback is bound to the reader's original brand and model before subsequent matching changes identity. It is accepted only for a confident name (at least 0.8), consistent photos and an exact normalized final model name/alias. Ambiguous results and identity changes discard it. The field is optional for older responses; blank, oversized, markup/URL and promotional/authenticity claims are rejected. The prompt asks for at most 32 words; validation caps at 40 words / 240 characters and instructs the model to omit uncertain facts.

The client also has a small exact-name `WatchStoryFacts` fallback for known models when an older server response has no story. It never fuzzy-matches a lookalike or guesses an exact reference. Sources reuse `0022_watch_model_fun_fact.sql` (Submariner, Speedmaster and Black Bay) and the sourced Royal Oak, Nautilus and Monaco entries in `docs/birth-year-facts.md`. The Datejust/Jubilee story is from [Rolex's 1926–1945 history](https://www.rolex.com/en-us/about-rolex/history/1926-1945); Santos family history is from [Cartier](https://www.cartier.mx/wssa0064-reloj-santos-de-cartier/p). A modern Santos reference does not inherit a 1904 release-date claim.

Stories wrap naturally beneath the name, with no heading or empty placeholder. The price page retains About this watch. Existing `scan_detail_opened` records fact shown/unavailable; `scan_price_search_viewed`, `scan_price_result_viewed`, `scan_price_search_cancelled` and `scan_price_retried` cover the new route. `scan_reading_cancelled` and `scan_ownership_back` record the new navigation actions.

## Verification

`WatchAppTests` covers story selection and cancellation with a late price answer followed by retry. Server tests cover optional response decoding, curated precedence, confidence, invalid copy, photo mismatch and changed identity. The UI map includes `ScanExperienceViews.swift` and `testScanPriceSearchCompletesBeforeOwnership`, which captures all six stages in Light/Dark. The pending-price journey verifies cancel/back/retry and saving unpriced. Existing paid/free, image readiness, failed estimate, evidence, manual ownership and large-text journeys remain regression checks. Inspect the selected native screenshots on a regular and smaller available iPhone; the mockups alone are not verification.

Verified on iPhone 17 Pro and iPhone 16e in Light/Dark, including accessibility XXXL, price cancellation/retry, no estimate, paid/free access and the shared onboarding result. Unit/schema and server suites pass. Native captures, corrections and run paths are in `docs/audits/scan-atelier-2027-01-02.md`. The server change has not been deployed by this task.
