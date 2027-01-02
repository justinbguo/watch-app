# Scan facts, motion and price waits — 2027-01-02

Scope: decision 0109, following the approved six-screen flow in 0108. The user requested rotating headlines with ellipses, more motion on both waiting screens, shorter price waits, and infrastructure that gives new scans model facts.

## Implemented

- Three rotating headlines per waiting screen, changing every 2.8 seconds within a reserved height. Front/caseback photos float separately; a moving light crosses the main photo. Price cards and the watch float independently. Reduce Motion removes spatial animation. Ready results always advance immediately.
- Shared server fact cache with provenance, same-call reader capture, bounded text-only fallback, per-model generation leases, six-hour empty/failure caching, and shared AI cost/quota enforcement. Known and unlisted model responses both use it.
- Timex T80 curated lineage fact from Timex's published history, with an exact-model client fallback for older responses.
- Request-inclusive 25-second price deadline, faster pending checks, short verified-purchase grace period and specific access/timeout/connection copy. No entitlement bypass.

## Verification

- All 381 `WatchAppTests` passed; two expected integration skips. Evidence: `/tmp/watch-app-verify/20270102-055849`.
- 187 shared Deno tests and all function/shared type checks passed; nine dedicated fact cases cover cache refresh and retaining cost for malformed provider content. Scan-lab: 48 passed.
- Local `supabase db reset` applied migrations 0031 and 0032; all pgTAP suites passed, including 14 fact-cache permissions, lease, seed and budget assertions.
- Full local HTTP Edge Function suite passed, including a cold unlisted Toki fact, repeat cache reuse, its generation cost record and a T80 scan receiving the curated fact. These use an AI stand-in, not claims of real provider research.
- Native iPhone 17 Pro: access failure in Light/Dark, full price journey in Light/Dark, accessibility XXXL journey and real-time rotating headlines all passed. Evidence: `/tmp/watch-app-verify/20270102-095743`.
- The initial UI run had large simulator stalls; its access fixture also lacked the local paid-plan setup. Setup was corrected and the affected journeys passed on rerun. The unit results from that run remain valid.

## Staging

The user confirmed that `timebox-staging` (`ofirhdvlwcmyiviuasmz`) is a test project despite the CLI's main-branch “production” label. Applied migrations 0031 and 0032 and deployed `identify-watch` version 30; retained its JWT verification. No entitlements were edited.

A real deployed scan of the app's bundled Casio GA-2100 image returned a model fact in 8.66 seconds. A second scan returned the identical cached fact in 7.71 seconds. The stored row records `origin=reader`, model `gpt-6.2-sol`, and `status=ready`. The temporary anonymous verification account was deleted. The T80 curated row is also present and ready on staging. Real scans were not performed on a T80 photo; the T80 response path was exercised in the local HTTP suite.

## Visual review

Reviewed actual simulator captures in Light, Dark and accessibility XXXL: headings remain readable and controls stay clear of the changing text. Both animated header values changed during native tests. Price-access failure stays distinct from insufficient market evidence. Large text uses scrolling and keeps the primary controls pinned; photos need not fit wholly above the footer at accessibility XXXL.

Native capture galleries: `docs/design-explorations/scan-atelier/rotating-light.jpg`, `rotating-dark.jpg`, `rotating-large-text.jpg`. The adjacent JSON files link each panel to its native screenshot. No unresolved P0/P1 issues identified in those selected screens. The additional motion and smaller-phone checks are recorded below.

- Additional iPhone 17 Pro checks passed: photo-library adjustment/evidence, purchase-to-price routing, and a recorded real-time header journey. Evidence: `/tmp/watch-app-verify/20270102-101816`.
- Native motion preview: `docs/design-explorations/scan-atelier/native-motion.mp4` and `.gif`. The two panels are eight-second clips of the real app from the recorded journey. Inspected frame sequences show all three headlines, stable control positions, moving photo light, independently floating photos/cards, and no fabricated progress or prices.

Migration 0032 aligns the admin dashboard’s pending/unknown fact-cost estimate with the spending cap (USD 0.005); actual billed costs still take priority.

- iPhone 16e: full six-step journey in Light/Dark and accessibility XXXL passed in `/tmp/watch-app-verify/20270102-101938`. Native galleries are `compact-light.jpg`, `compact-dark.jpg`, and `compact-large-text.jpg` in the same exploration folder.

Final staging check: identification version 30 is active with JWT verification enabled; migrations 0031–0032 are applied. The private cost helper remains unavailable to the read-only CLI role, as intended; pgTAP validates its behavior locally.
