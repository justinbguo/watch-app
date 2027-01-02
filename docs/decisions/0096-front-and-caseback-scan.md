# 0096 — Require the front and caseback before identifying a watch

Date: 2027-01-01
Status: Implemented; deployed to timebox-staging on 2027-01-01

## Problem

One front photo often names a family but cannot distinguish versions. An optional caseback correction after the result misses evidence that could improve the first answer. A guessed reference must not silently determine an exact version's price.

## Decision

The photo path requires a front image followed by a caseback image, from camera or library. The app makes no identification request before both are prepared. Each photo is checked for blur/glare and read with Vision OCR. Library caseback images retain the full frame so small edge engravings are not lost to the front-photo saliency crop. The caseback can be retaken independently; retaking the front clears both. Quality warnings remain overridable, because some backs have no text. Capture is disabled while preparation runs. Search/manual and the onboarding sample remain independent paths.

The service boundary requires both images. `identify-watch` accepts `image_base64`, `ocr_text`, `caseback_image_base64` and `caseback_ocr_text`. Each image is capped at 10 MiB and validated before reserving quota; the JSON envelope allows 28 MiB. Older clients may still send one front image. Both images and separately labeled, untrusted OCR go to the primary reader, cross-vendor fallback, and any paid second read. Existing budget reservations and cost logging remain in place. Reverse-image lookup receives only the front. No new provider or dependency is introduced.

The reader separates `caseback_reference` (actually visible) from `optional_candidate_refs` (inferred), and reports `photos_consistent`. An incompatible pair yields unknown. To return `observed_reference`, the full code must also appear in phone OCR, match a reference under the same catalog brand, and agree with available model/color/material evidence. Partial numbers, serial/calibre labels and mere guesses cannot select a reference. Conflicting known models yield a choice. Missing/uncorroborated codes retain existing model matching; this is deliberately conservative. Common brand abbreviations are normalized before the candidate RPC. A web-assisted reread reloads candidates for its new name.

An observed reference passes to the existing `PriceTicket.reference` path. The initial model estimate is cleared so it cannot be mistaken for that version's value. Existing pricing may still return a labeled model estimate when the version has no price. The `:unpriced` group no longer shares an online cache key across different references: absent prices are not evidence of equal value. No schema migration: the confirmed reference uses existing collection fields and price/feedback paths.

TimeBox does not store the back image or raw back OCR. Only the front follows existing temporary artwork storage. Events record capture side and whether a scan includes the back, never engraving text. Existing AI-provider handling applies to both images. Before production rollout, the privacy description needs to cover both photos; human deployment is required.

## Verification

Backend unit tests exercise two-image validation, primary/fallback payloads, exact corroboration, partial/serial/movement rejection, conflicting models, wrong colors/materials and aliases. iOS tests verify paired HTTP transport, observed-reference tickets and old-response compatibility. UI journeys cover the required second step, front retake, back quality warning/retake, automatic reference pricing, and the existing scan/save/error paths in Light and Dark.

Simulator fixtures cannot measure real recognition accuracy. Before claiming an accuracy improvement, evaluate labeled front/back pairs, including blank, reflective, aftermarket and mismatched backs. Requiring a second photo improves available evidence but adds friction and does not guarantee that a reference is printed or readable.

Local checks on January 1: Edge Function type checks passed, 141 backend unit tests passed, and 21 scan-lab tests passed. The iPhone 17 Pro simulator ran 343 iOS unit/schema tests with two intentional skips and no failures. All four new caseback journeys passed. Screenshots were inspected at normal and maximum accessibility text sizes, plus Light/Dark result and quality-warning states. The large-text review caught clipped instructions; the reticle now shrinks and both captions wrap, with capture controls remaining visible.

Across the affected UI run and focused reruns, all 20 active journeys passed; the opt-in reel performance journey remained skipped. Existing save/detail checks needed their test helpers corrected to select the visible Collection title rather than a one-point marker or the mounted Profile's duplicate name. Price-persistence tests now enable the existing test Annual plan; Free-tier coverage remains separate. The final reruns covered reference-price persistence, unlisted watches, old prices, unavailable estimates, confirmation, and Collection/detail navigation. No live provider accuracy benchmark was performed.

## Staging deployment — January 1

Deployed `identify-watch` version 27 and `watch-price` version 26 to `timebox-staging` (`ofirhdvlwcmyiviuasmz`). Both are active with JWT verification still enabled. No production project, migrations, secrets, or scan limits were changed.

Staging already contained newer scan diagnostics, artwork reuse and follow-up questions from `watch-app-scan-failures` commit `5f62b5c`. The downloaded identification bundle matched that checkout. To preserve those features, the deployment was built in `/tmp/timebox-caseback-deploy/merged` from that baseline plus the two-photo change, with conflicts resolved and all 167 combined backend tests and type checks passing. The deployed reader keeps its existing fifth argument for follow-up conversations and adds the initial caseback as the sixth argument. Both initial and web-assisted reads receive the pair.

The reproducible [deployment patch](0096-staging-caseback.patch) applies to that baseline. Future deployments must include this integration: this branch's standalone backend tree predates the newer staging follow-up work. The upload used `supabase functions deploy identify-watch watch-price --remote=ofirhdvlwcmyiviuasmz --use-api --import-map <deployment-copy>/supabase/functions/deno.json --yes --workdir <deployment-copy>`. The explicit import map is required for server-side bundling.

Live smoke checks passed: health returned 200, both functions rejected unauthenticated requests with 401, three invalid caseback payloads returned 400 after authentication, and invalid pricing input returned 400. The temporary anonymous test account was deleted afterward. These checks exercised deployment, authentication and input validation without paid AI calls; real-photo recognition accuracy remains unmeasured. An Xcode run must configure `SUPABASE_URL` and the public anon key for this staging project; the app's tester controls display `Server: timebox-staging` when connected correctly.
