# 0098 — Gallery throughout TimeBox

Date: 2027-01-01
Status: Accepted; typography revised by decision 0099

## Context

The scan design study exposed competing text weights, oversized owner inputs and too many equally prominent explanations. The collector approved the Gallery direction and asked that its language extend through the entire app.

## Decision

The original broad serif treatment is superseded by decision 0099: Inter owns page titles, complete watch names and everyday values. Instrument Serif is limited to the Collection total and paywall headlines/offer. JetBrains Mono remains for compact monetary evidence, references and dates. Warm paper and evening green form the adaptive canvas. Existing fonts and components suffice: no dependencies, vendors or schema changes.

`AppTheme` owns the roles, palette and 24 pt screen inset. `GalleryWatchIdentity`, `GalleryWatchCaption`, `GalleryFactRow` and `GalleryEyebrow` centralize maker/model hierarchy and short evidence. All interface copy uses natural case, including maker/category labels and grid captions, with no added eyebrow tracking. Never apply all-caps styling. Preserve actual brand acronyms, references and codes. Grid models have two lines. Accessibility-size fact rows stack vertically.

Apply the hierarchy to Collection, Wishlist, watch details, Feed, Profile, Leaderboard, settings and paywalls. Feed/chat reading and utility controls remain practical Inter. Watch Detail puts identity above a complete watch on the shared canvas, followed by value and chart. Onboarding keeps its green stage, camera keeps its functional HUD, and share posters/rescue keep their intentional immersive surfaces.

## Scan and paywall

Identification remains free of pricing work (decision 0097). The result first gives maker/model, artwork and aligned facts. `Why this match` reveals rationale and correction tools; `About this watch` reveals longer history. `scan_detail_opened` records the section. Paid results feature a compact identity, Inter estimate and evidence.

`ScanPaywallContext` holds the current identity/photo only for the transient `scan_price` placement and clears on completion/reset. This gives the paywall a recognisable watch above stacked Annual, Monthly and Lifetime rows. The CTA remains pinned; overflow content scrolls at larger text sizes. Billing, entitlement verification and plan amounts are unchanged. Dismissing this placement still returns directly to `Save to collection`.

Confirmation leads with `Make it yours.`, a compact 72 pt identity and a quiet optional purchase-price field. Saved leads with `A good addition.`; an unvalued save says `Your watch and its details are saved.` rather than treating the missing paid estimate as an incomplete save.

## Verification

Run `WatchAppTests` and the helper-selected affected journeys; inspect actual Simulator screenshots for main tabs, details, Light/Dark scan flows, paywall, confirmation, Saved, accessibility text and a smaller phone. Existing scan purchase/dismissal assertions continue to cover the access boundary. Do not change production or deploy as part of the visual rollout.

Accessibility refinements: primary labels wrap and grow vertically, the empty Collection hint becomes a full-width Add button, and timeframe rails scroll at accessibility sizes. Unit coverage verifies scan context clears after dismissal and cannot appear in unrelated paywalls.

At accessibility text sizes, paywall billing and legal links join the scroll content while the main action stays pinned. Legal links stack and wrap. Gallery eyebrows and grid maker captions use natural case and zero tracking at every text size. The large-text journey scrolls through plan selection and the complete legal footer.

## Verified rollout

The final unit suite completed 350 tests with zero failures and two opt-in skips (live cloud sync and poster mockups). Fifty unique UI journeys passed across the affected selection and targeted reruns; the opt-in reel performance journey remained skipped. Coverage includes free scan dismissal, paid purchase continuation, corrections/evidence, unlisted and missing-price results, owner input, saving, core tabs, collection editing, messaging, social navigation, settings and onboarding.

Reviewed Simulator screenshots on iPhone 17 Pro and iPhone 16e, in Light and Dark. The largest text setting was checked through capture, identification, plan selection, billing and legal links. Shared headlines and surfaces carry through the core tabs; watch artwork stays whole; compact evidence remains subordinate to the watch or value. Default-size plan rows and the trial timeline have clearance above the CTA. Larger-text content scrolls while the primary action stays reachable. Updated UI selectors scroll cards clear of the tab bar and wait for dismissed disclosures before the next tap.

The palette's secondary text has 5.15:1 contrast on the Light canvas; tertiary text uses `#697066` for 4.57:1. The final preview uses actual Simulator captures. No dependencies, backend/schema changes, commits or deployments were required for this design rollout.

Natural-case follow-up: removed uppercase transformations and extra tracking from shared maker/category labels and grid captions at every text size. Chart controls display `All` while retaining existing identifiers. Rebuilt on iPhone 17 Pro; all 350 unit tests completed with two opt-in skips and zero failures, and the core-screen plus free scan/paywall/save journeys passed in Light and Dark. Refreshed the implementation preview from those captures.
