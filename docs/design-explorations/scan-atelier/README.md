# Scan experience — approved direction

January 2, 2027. **Approved by the user for implementation.** These are composed mockups using TimeBox's fonts and existing watch artwork, not Simulator screenshots. The native implementation follows decision 0108; native test captures are separate verification evidence.

## Feedback recorded

- Reading your watch feels boring and unconsidered.
- The watch reveal feels plain and does not reliably deliver a fun fact beneath the watch's name.
- The current looking-for-a-price presentation needs a full redesign.
- Insert a distinct price-search screen before the normal save-to-collection path.
- Make the whole journey feel more premium, professional and magical.
- Draft mockups first; wait for design approval before implementation.

## Proposed direction

Keep the Gallery identity and make the watch the visual thread through the journey. Use deliberate changes of scale, warm paper / evening green, full watch cutouts, restrained studio illumination, and continuous movement between stages. Inter retains equal emphasis for brand and model; the collection total alone uses Instrument Serif. Actions retain flat emerald fills, 16 pt corners and at least 52 pt height.

**Read → Reveal → Find price → Price result → Ownership → Saved.**

| Moment | Proposed presentation | Completion / action |
| --- | --- | --- |
| Read | Paired front/caseback photographs on an inspection surface, with a soft optical pass and one readable activity status. The real collector photos remain identifiable. | Identification response advances immediately. Cancel remains available. |
| Reveal | Large complete watch, unified name and a short factual story immediately beneath the name. Evidence and three useful observed traits sit lower. | Find the price explicitly starts the paid lookup or its existing paywall. |
| Find price | **New dedicated screen.** The same watch moves into a small composition of abstract listing cards. No amounts or fabricated progress percentages. | A real response goes to the price result. No save action on the normal pending screen. |
| Price result | Compact watch, a clear value/range, honest basis and listing evidence. An unconfirmed reference gets a range-led model estimate. | Continue opens ownership. It does not save yet. |
| Ownership | Compact identity, optional purchase price, condition, box/papers and Add its story. | This is where Save to collection lives. |
| Saved | The watch settles into place; a small success mark and updated collection total confirm the actual save. | See my collection / Scan another. |

The mockups show a paid collector's successful path. Free access, image readiness, uncertain scans and failed lookups remain explicit branches, described below. Changing from Save to collection on the price page to Continue makes the action describe what it actually does.

## Motion proposal

- **Read:** the photos settle once, then a low-contrast light pass crosses the front photo while one activity indicator remains visible. Front / Caseback checks mean the photos have been captured, not that their contents have been authenticated. The photos stay still while reading; no spinning watch carousel.
- **Reveal:** on a real answer, the photograph recedes and the matching cutout appears in the same visual center. If artwork is still generating, keep the actual photograph and show the identity/fact immediately. When the image is ready, use the shared reveal spring with a small scale change (about 0.97 → 1) and opacity. One success haptic, not one per text row.
- **Search:** the watch scales down as two abstract listing cards settle behind it. A restrained shimmer suggests active work; cards have no fictitious prices, seller marks or completed-result counts. Real backend state owns the readable status.
- **Price:** the result appears once, without rolling through fake prices. Keep the evidence and primary action stable.
- **Save:** only after the write succeeds, the watch moves into the saved composition and the real collection total updates. A short checkmark arrival replaces a confetti shower.
- **Reduce Motion:** use immediate state changes and brief crossfades; no photo sweep, shimmer or spatial travel. The same content and actions remain available.
- Transitions are interruptible, use existing AppTheme motion, and never add a minimum wait. A cached price can resolve immediately; the new route must not delay an already available answer to show a loading animation.

`reading-motion.gif` is a small study of the optical pass only. It is not a preview of the full native transition or a timed identification sequence.

## The missing fun fact

The checkout already contains the inline fact placement in `WatchScanResultView`, but it disappears when `result.scan.funFact` is absent or blank. That observation identifies a dependency, not the cause of the user's live missing fact.

The approved implementation prefers `watch_models.fun_fact` and requests a short reliable model story within the existing identification call. This generated fallback is constrained and matched to the final identity; it is not independently researched evidence. A small curated client fallback also covers exact known models on older responses. No separate AI call is added. Missing or uncertain facts remain absent and are tracked for content improvement. Long facts wrap at larger text sizes. See decision 0108 for validation, source precedence and provenance.

The example is about the **Santos family**, not a claim that the modern Santos Medium reference was released in 1904. Cartier describes the 1904 origin as a response to aviator Alberto Santos-Dumont's wish to read the time in flight: [Cartier's Santos history](https://www.cartier.mx/wssa0064-reloj-santos-de-cartier/p). The hands-on-controls detail also appears in the [Cartier Time Art exhibition press material](https://www.marinabaysands.com/content/dam/singapore/marinabaysands/master/main/home/company-information/media-centre/October2011/1011%20ArtScience%20Museum%20at%20Marina%20Bay%20Sands%20hosts%20the%20first%20Cartier%20Time%20Art%20exhibition%20in%20Asia.pdf).

## States the implementation must preserve

- **Paid access:** Find the price is the explicit request. Free collectors see the existing scan-price paywall. Dismissing it preserves the identified watch and the unpriced ownership/save path; no background price lookup is scheduled. This proposal does not authorize automatic paid searches.
- **Artwork pending / failure:** show identity and its available fact with the captured photo. Keep the existing image-readiness gate on progression; retain Creating image… / Try image again. No unrelated stock cutout may pretend to be the identified watch.
- **Uncertain identity:** retain the captured photos and focused follow-up/correction flow; do not show a confident reveal or an exact-reference claim before evidence supports it.
- **Price cancelled:** cancel the visible search, preserve the identification, and offer an explicit route to continue without a price. Do not silently save or relaunch the search.
- **Slow search / offline / no evidence:** keep the watch and explain the actual state. Offer Retry and Continue without a price when the request fails or yields too little evidence. Missing amounts never become zero or sample values.
- **Reference uncertainty:** distinguish model estimates from reference-specific evidence. No confidence score, authenticity badge or narrower range is manufactured by the design.
- **Asking prices:** never label asking-price evidence as sold comps. Counts render only when actually supplied. The illustrated range is sample layout data, not a proposed statistical computation or market valuation.
- **Ownership:** keep all four supported condition options (Unworn, Excellent, Good, Fair), optional details, Free cap enforcement and draft preservation. Chips wrap or stack when text grows.
- **Save failure:** remain on ownership, retain inputs and offer retry. Saved never appears before persistence succeeds.
- **Saved value:** respect existing plan/price privacy rules and unknown valuations. A free or unpriced path must not imply that a missing market value was computed.
- **Accessibility:** native implementation still needs small phones, long names, Dynamic Type, VoiceOver, both appearances, minimum touch targets and Reduce Motion verification. These fixed-size mockups do not prove those behaviors.

## Files and review

- `light-storyboard-1.jpg` / `light-storyboard-2.jpg`: the complete six-screen direction.
- `dark-storyboard-1.jpg` / `dark-storyboard-2.jpg`: the same layouts in the existing evening palette.
- `light-01-reading.png` through `light-06-saved.png`, and matching `dark-*` files: individual screens at 3× a 402 × 874 pt composition.
- `reading-motion.gif`: optical-pass study.
- `render.py`: repeatable proposal renderer using existing Pillow, bundled fonts and bundled artwork. The front photo is a staged composite; the caseback is an original illustrative drawing. Neither is a real uploaded customer photo.

The storyboards were visually inspected for composition, cropping, text fit and light/dark contrast. They were originally delivered without app changes. Native UI verification, unit/schema checks, analytics and Living Documentation updates are part of the subsequent approved implementation in decision 0108. Search presentation/cancel/failure and fact availability are covered by scan analytics without recording raw photographs or engraving text in those events.

Approved scope: the six-step structure, paired-photo reading composition, story beneath the name, dedicated price-search composition, and restrained motion. The user subsequently clarified that identification should also supply the story; decision 0108 adds it to the existing identification response.

## Native implementation

`native-light.jpg`, `native-dark.jpg` and `native-large-text.jpg` are actual SwiftUI Simulator captures, separate from the composed proposal. Their adjacent JSON files identify the original test attachments. They use synthetic Debug fixture photographs and deterministic sample prices. See [native review and verification](../../audits/scan-atelier-2027-01-02.md).
