# TimeBox app integration audit — January 1, 2027

Several completed changes live in separate working copies and are absent from the current app source. The staging backend also runs a different combination of changes. Rebuilding the current checkout alone cannot restore all of these features.

This audit inspected `/Users/justin.guo/Desktop/watch-app` on `ai-scan-2` at `407cb22`, including its uncommitted changes, the other local worktrees, generated Xcode project, existing device/simulator build products, connected iPhone app metadata, and downloaded staging function sources. No application source, phone installation, server data, or deployed functions were changed.

## Confirmed missing integrations

| Priority | Change | Current app / server | Where the implementation exists |
| --- | --- | --- | --- |
| High | Add Watch source tray: camera, gallery, paste a link, search | The current app starts directly on camera. There are no menu/URL stages or `WatchLinkImporter`. Photo import from the camera remains available; the missing piece is the source tray and link import. | Uncommitted work in `../watch-app-add-watch-menu`, branch `feat/add-watch-source-menu`; its decision `0095-add-watch-source-tray.md`. |
| High | Browse/search all server catalog models | Search and Wishlist discovery still use the 42 bundled references. `ServerWatchStore`, its refresh wiring, and the browse-model migration are absent here. Watches added to the server therefore do not become browsable through this implementation. | `feat/catalog-browse`, commit `833d8e5`, also included in `fix/scan-failures`. |
| High | Ask follow-up questions when identification is uncertain, including typed answers | Current `ScanResponse` does not decode `can_follow_up` or `question`; the flow has no question stage or follow-up service request. Staging already supports these responses. Rebuilding this app does not restore the UI. | `feat/scan-follow-up` (`d52ccc7`) through `fix/scan-failures` (`5f62b5c`). |
| High | Exact-complication pricing safeguards | The runtime `PriceSubject` and listing filters here lack the rare-complication implementation. The downloaded staging pricing code lacks it too. This audit did not perform live price lookups or quantify valuation error. | `fix/exact-watch-price`, commit `6414623`; includes `scan/features.ts` and regression tests for rare complications. |
| High | Identification without initial pricing, and server-enforced paid lookup | Local code implements decision 0097, but deployed staging does not match it. Downloaded identification still calls `estimateFor` and can return an initial estimate; deployed `watch-price` authenticates the owner but lacks local `requirePriceAccess`. The client UI gate is not equivalent to server enforcement. | Current uncommitted `identify-watch`, `watch-price`, and `_shared/price_access.ts`; must be integrated with staging's newer follow-up/diagnostic work before deployment. |

Evidence in the current checkout:

- `apps/ios/WatchApp/Models/WatchCatalog.swift`: `references` is `SampleWatchCatalog.all + extraReferences`; `AddWatchFlow.initialStage` is `.camera`; the stage enum has neither menu/URL nor questions.
- `apps/ios/WatchApp/Features/Collection/AddWatchSheet.swift`: search reads `WatchCatalog.references` and `WatchCatalog.search`; the flow has the new paired capture but no follow-up questions.
- `apps/ios/WatchApp/Models/WatchScan.swift`: `ScanResponse.CodingKeys` omits the server's follow-up fields.
- `supabase/functions/_shared/scan/price.ts`: runtime `PriceSubject` does not carry the rare-complication features from `6414623`.
- `supabase/functions/watch-price/index.ts:304`: local paid-access check that is absent from downloaded staging version 26.

## Staging is a different combination of changes

Read-only inspection of `timebox-staging` (`ofirhdvlwcmyiviuasmz`) found active `identify-watch` version 27 and `watch-price` version 26, both updated January 1 at 13:04 EST. Their downloaded source exactly matches the preserved `/tmp/timebox-caseback-deploy/merged` deployment copy, and differs from this checkout.

That deployment combines `fix/scan-failures` with the required front/caseback patch. This is documented in decision 0096. It preserves follow-up questions, scan diagnostics, and artwork reuse, but predates the local identification/paid-pricing separation. Deploying this checkout's functions wholesale would risk discarding those staging features.

Downloaded source evidence:

- `/tmp/timebox-app-audit/identify/supabase/functions/identify-watch/index.ts`: initial `Promise.all` includes `estimateFor`; response includes `can_follow_up`; follow-up handler is present.
- `/tmp/timebox-app-audit/price/supabase/functions/watch-price/index.ts`: authenticated scan ownership checks are present; the paid entitlement check is absent.
- `/tmp/timebox-audit-staging-functions.json`: read-only deployment inventory.

No authenticated pricing request, paid AI request, production change, or deployment was performed for this audit.

## Recent changes that are present

The current source and the latest local simulator and iPhone build products contain:

- Required front and caseback capture.
- Imported-photo adjustment controls.
- Photo-centered `Reading your watch` inspection.
- Artwork readiness gating (`Creating image…`) and retry handling.
- The available watch fact beneath the identification title.
- Unified Inter watch names, restrained serif accents, Gallery colors, and neutral secondary buttons.
- The client-side explicit paid-price flow and save-without-valuation route.

Every current Swift source has an entry in the generated Xcode project's source phase. The four new photo/evidence files are included. This is not a missing-Xcode-source-file problem.

The local iPhone build product was rebuilt at 22:26 EST and contains the newer scan markers. This does **not** establish that this exact binary is installed on the physical phone.

## Build identification is insufficient

The connected iPhone 17 has a developer-built TimeBox installation reporting `0.1.0 (1)`. All inspected older build products and simulator installations report the same version. The app's normal version metadata cannot identify its source revision or uncommitted feature set.

Before this audit's rebuild, the iOS 26.0 iPhone 17 Pro simulator had the 22:24 build with staging configuration. Other simulators held builds from December 24–January 1, several without bundled server configuration. For example, the iOS 26.1 iPhone 17 Pro held a December 24 build, and the iOS 26.0 iPhone 16e held a January 1 19:18 build, before the latest photo-centered scan updates.

The user's exact observed installation was not identified from the request. Installed iPhone metadata alone cannot confirm its build age. No physical-phone app replacement or data reset was attempted.

`project.yml` also intentionally leaves Release Supabase settings empty. A Release/TestFlight build requires an explicit connection configuration; simulator fixture success does not verify this path.

## Additional work that must be classified before consolidation

- `feat/timepiecepedia-import` has four commits absent from current history, ending at `1fccacc`. These are catalog import tools, not proof of a missing iOS screen or of missing server records. This audit did not inspect imported database contents.
- `watch-app-scan-borrow` contains extensive older uncommitted work overlapping features already here. Its changed-file count is not a list of missing features; do not merge it wholesale.
- Exa pricing and Grailzee sold-comparable research are explicitly local experiments under decision 0095. They have not been integrated into runtime pricing by design.
- Older scan animation/typography changes on other branches overlap or are superseded by decisions 0098–0104. Commit absence alone does not make those old designs requirements to restore.
- Living documentation contains conflicting historical statements: for example, early AGENTS.md paragraphs prescribe serif watch identities while its later decision-0099 paragraph prescribes Inter; docs/brief.md still describes separate maker/model grid captions before its newer combined-title guidance. These should be reconciled during consolidation.

## Verification

Fresh audit run: `/tmp/watch-app-verify/20270101-223231` on iPhone 17 Pro, iOS 26.0.

- `WatchAppTests`: 354 tests, two expected skips, zero failures, including schema contracts.
- All four focused UI journeys passed with zero failures: core screens, scan identification/pricing/save, photo adjustment/evidence, and free price-paywall dismissal/save. UI execution took 342 seconds.
- Reviewed fresh screenshots of Collection, Wishlist, Feed and Profile, plus Light/Dark identification, photo adjustment, photo-centered inspection, the contextual paywall, and saving without a valuation. The newer design, inline fact and neutral secondary action are visible. The photo-adjustment test intentionally rotates and drags the image before its capture, then resets it before continuing.
- Reviewed screenshot contact sheets: [core screens](/tmp/timebox-app-audit/core-screens.jpg) and [scan screens](/tmp/timebox-app-audit/scan-screens.jpg). Full-resolution attachments and `summary.txt` remain in the audit run directory above.
- Generated-project source membership: no missing Swift files.
- `git diff --check`: passed.

UI tests deliberately use offline fixtures and disable Supabase. Passing them verifies the current checkout's layout and state transitions, not deployed integration, real recognition accuracy, or the physical phone's installed binary.

## Recommended integration order

1. Preserve the current uncommitted design and paired-photo work as the integration baseline.
2. Bring in the missing catalog and follow-up implementation from `fix/scan-failures`, retaining the current design, photo adjustment, image gate, and required caseback flow. Reconcile conflicting migration/decision numbers.
3. Integrate the source tray and link importer with the current paired-photo flow; its older `prepare` implementation cannot simply replace the new one.
4. Combine exact-complication pricing and the local paid-access/identification separation with the staging diagnostic and follow-up code. Validate the combined backend and matching client contracts.
5. Add a visible build identifier that distinguishes revision, local changes, build time, and server; then install one verified combined build on the intended test device.
6. Re-run affected journeys, review screenshots, and verify staging integration. Production changes remain human-only under AGENTS.md.

The findings above describe the checkout at audit time. The subsequent authorized integration is recorded below.


## Authorized integration follow-up

The missing source tray/link import, server catalog, scan follow-up questions/diagnostics and exact-complication matching have been combined with the current Gallery, paired-photo, image-readiness and explicit-paid-pricing implementation. See decision [0105](../decisions/0105-integrated-add-watch-and-scan.md). Older competing scan visuals and local-only pricing research were not imported into runtime.

The combined backend passed local database/schema tests, 174 shared tests and the stand-in HTTP harness, then was deployed to timebox-staging. The phone build `0.1.0 (2)` was installed in place on the connected guo phone and its running process verified. The initial 369-test iOS unit suite passed with two opt-in skips. New feature journeys passed after correcting an imported-photo handoff cancellation; all 60 regular affected UI journeys have passing results across the broad run and targeted reruns. The two dedicated performance journeys also passed; full evidence and the final phone-install status are recorded in decision 0105.
