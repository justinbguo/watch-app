# Task: Save action after the scan price paywall

- Goal and user-visible outcome: keep Find the price on the identified-watch screen and reveal Save to collection beneath it after the price paywall is closed. Save opens the existing ownership details before persistence.
- Done when: save is absent before dismissal, both actions are visible afterward, Find the price can reopen the paywall, and saving preserves the watch without a price or background lookup. Purchase still resumes pricing.
- Owner: Codex, this task; no parallel writers.
- Branch / worktree name: `fix/scan-save-action`, `/private/tmp/watch-app-scan-save-action`.
- Base commit: `ea84458a1d7e14f94fa89111d88bcf0771f86e78` (`ai-scan-2`, integrated foundation).
- Owned files: AddWatchSheet.swift, ScanDemoViews.swift, WatchScan.swift, affected scan unit/UI tests, and the relevant product/design/verification guidance.
- Shared-file owner / coordination: this task owns the shared scan result view and model changes. No AppState, project, migration or dependency changes; update existing decision 0110 rather than allocating a new number.
- Dependencies and integration order: depends on the committed `ai-scan-2` foundation above. Review as a dependent draft PR; do not merge older worktrees wholesale.
- Integration owner: this task prepares the isolated change and verification; a human reviews and integrates it with the foundation.
- Verification: WatchAppTests plus affected scan dismissal, price-access recovery, artwork-readiness, purchase and large-text journeys; review Light/Dark and large-text screenshots.
- Constraints: keep StoreKit/server entitlement enforcement, existing ownership fields, paid cancellation/error behavior and artwork readiness.

## Handoff

- Final commit / draft PR: `fix/scan-save-action` targets `ai-scan-2`. The user approved publishing the exact committed foundation revision above so the dependent draft PR contains only this task. The final commit and PR are linked in the task handoff.
- Checks: `WatchAppTests` (including schema contracts), Free paywall dismissal/save, rejected-access recovery/reopen, artwork gating, largest-text controls, purchase continuation, delayed access after purchase, and price-search cancellation all passed on iPhone 16e (iOS 26.0); existing opt-in unit checks remained skipped.
- Command: `WATCH_SIM='iPhone 16e' .cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --only WatchAppTests --only testScanPricePaywallDismissalSavesWithoutValuation --only testScanPriceAccessFailureOpensPaywall --only testScanImageFinishesBeforeOpeningPricePaywall --only testScanCasebackAtLargeText --only testScanPricePurchaseContinuesToEstimate --only testScanSaysWhenItIsStillLookingForAPrice --only testScanPricePurchaseWithDelayedAccessDoesNotReopenPaywall`.
- Evidence: `/tmp/watch-app-verify/20270102-114644/summary.txt`, `run.xcresult` and exported screenshots. Reviewed [Light, Dark and largest-text captures](scan-save-action-preview.jpg); both actions remain reachable and the save action sits beneath Find the price, without new blocking visual issues.
- `git diff --check` passed. Source code was unchanged during and after this verification.
- Limitations: simulator fixtures do not verify live StoreKit/backend behavior or install the build on a physical phone.
