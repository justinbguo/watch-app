# 0105 — Integrate Add Watch sources, server catalog and scan follow-ups

Date: 2027-01-01
Status: Integrated; deployed to staging and installed on the development phone.

## Context

The app integration audit found missing work in sibling branches/worktrees, plus staging functions that predated identification-before-paid-pricing. Rebuilding the current checkout alone could not restore those features. The existing uncommitted Gallery design, required front/caseback capture, photo adjustment and artwork gate are the integration baseline.

## Decision

Bring the source tray/link importer from `feat/add-watch-source-menu`, catalog browsing and follow-up/diagnostic work through `fix/scan-failures`, and exact-complication pricing from `fix/exact-watch-price` into the current implementation. Preserve the current single Gallery result and photo-centered inspection; do not restore the old reel, separate found/price pages or superseded typography. Exa and catalog-import research remain outside runtime integration.

The source tray offers camera, gallery, link and search. Imported photos retain an adjustment step and require a caseback before identification. The popup host preserves flow state when its tray/full-card/full-screen style changes. Search and Wishlist include server models cached on disk through a thin service, refreshed at launch/browse with a ten-minute freshness bound and no timer. Missing server prices and histories stay absent.

Uncertain identification can ask choice/typed/back-photo questions. Skipping preserves the best answer; failures do not discard it. Follow-ups still return no initial estimate. Ready artwork gates the final result action. Pricing starts only from the explicit action and checks effective paid server entitlement before any price work. Rare complications require compatible evidence and cannot use a broad model fallback. Reference evidence carries typed/photo/suggested provenance.

Migrations 0027–0030 add evidence, browse RPCs and private diagnostic/failed-photo retention support. These migrations were already present on timebox-staging; local and remote versions match through 0030. No production deploy or data mutation is authorized. The integrated development app is version 0.1.0 build 2, visible beside its server in Tester controls; install it in place without resetting the phone's collection.

Analytics include source selection, link lookup/failure, server catalog refresh/pick, follow-up answers, reference provenance and existing photo/artwork/paid-lookup events. No new dependency or vendor is introduced.

## Verification

Local database reset and all pgTAP checks pass. Edge Function type checking, 174 shared unit tests, the full stand-in HTTP harness, and 48 scan-lab tests pass. The final iOS unit run passes 369 tests with two expected opt-in skips.

The affected selection ran 62 UI tests: 56 passed, four navigation/accessibility interactions failed, and the two opt-in performance journeys skipped. Targeted reruns then passed all four failed journeys: core screens/Wishlist navigation, Collection layout switching, Add Watch at the Free cap, and reference-specific pricing. Final source-menu/gallery, link import, choice/back questions and tour journeys also pass. All 60 regular selected journeys therefore have passing results; both opt-in performance journeys subsequently pass through their dedicated scripts.

Evidence:

- Broad regression: `/tmp/watch-app-verify/20270101-225906`.
- Final unit/menu/link/questions/core checks: `/tmp/watch-app-verify/20270101-230521`.
- Collection controls, cap and updated tour: `/tmp/watch-app-verify/20270101-232321`.
- Reference-specific pricing: `/tmp/watch-app-verify/20270101-233203`.
- Backend/local HTTP logs: `/tmp/timebox-integration/backend-tests.log`, `http-tests-4.log`, `db-tests.log` and `lab-tests.log`.
- Reviewed Light/Dark menu and questions, core tabs, gallery/caseback, identity-only result, price paywall, unvalued Saved state and photo inspection. Contact sheets are `/tmp/timebox-integration/final-screens.jpg` and `scan-regression-screens.jpg`. No remaining P0/P1 visual finding in these reviewed screens.

One Debug performance diagnostic run against local Supabase recorded zero requests, zero failed requests and zero measured CPU seconds over the ten-second idle window. Main-thread samples measured 0.1% busy during the scripted scan wait and 7.0% during tab navigation. Both dedicated UI journeys passed. These are short diagnostic samples, not release benchmarks. Logs and call trees are under `/tmp/timebox-integration/perf-*`. `git diff --check` passes.


## Staging and phone

Staging deployment updated `identify-watch` to version 28, `watch-price` to version 27, and `watch-artwork` to version 25. All three report ACTIVE and reject unauthenticated POSTs with 401. Existing staging migrations matched through 0030, so no remote migration or catalog/data push was performed. Real paid AI lookups were not used for validation.

An isolated Debug device build succeeded. The built app includes the staging URL and public key (key not printed), with bundle `app.watchcollection.WatchApp` and version `0.1.0 (2)`. It was installed in place on guo phone, then launched after the collector unlocked it. Device metadata confirms version/build and the running process. No phone data reset or uninstall was performed. After the navigation adjustments, a fresh device build succeeded and was installed in place again. The phone had relocked, so the final automatic reopen was blocked by iOS; the final installation itself succeeded. The user can reopen TimeBox after unlocking. No further unlock or routine confirmation was requested.

A separate authenticated local HTTP request verified the actual sorted/paginated `browse_watch_models` endpoint and all client response fields. Its temporary local auth user was deleted after the check.

Screenshot review tightened the source hero artwork to stay inside its card and removed the legacy green header from Gallery questions. Collection and Wishlist horizontal rails now reserve at least 44 pt for interaction. UI helpers scroll the actual Wishlist rail and bring complete control frames on screen before hit-testing; existing camera journeys enter through the source tray.
