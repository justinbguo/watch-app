# 0110: Recover rejected price access through the paywall

Date: 2027-01-02

## Decision

Free collectors still see the contextual `scan_price` paywall immediately after choosing Find the price. If cached or tester-only paid access causes the client to start a lookup that the server refuses, the existing short access-verification grace period now ends at that same paywall, preserving the identified watch and photographs.

Paywall completion records a successful purchase or restore in that presentation. Cached paid access alone cannot resume pricing when the collector closes the paywall. Close keeps Find the price and reveals a neutral filled Save to collection button beneath it, skips rescue, and permits saving without a valuation or pending price ticket. Save opens the existing purchase-price/condition details before the final save. The secondary action stays hidden until dismissal. Find the price explicitly reopens the paywall, including when a cached paid plan was previously rejected; it does not start another rejected search first. Closing does not revoke an existing plan.

After a purchase or restore, pricing resumes. If server verification is still delayed, retain the existing access explanation, retry and continue-without-price actions instead of repeatedly reopening the paywall. Each scan automatically presents the price paywall at most once. The recovery emits `scan_price_access_paywall`; existing `paywall_viewed`, purchase, restore and skip events remain.

The server entitlement gate and verified-webhook ownership of entitlements are unchanged. No backend deployment, migration, dependency or price search for a free account is introduced.

## Verification

`WatchAppTests` covers explicit paywall outcomes, cached paid access on dismissal, successful purchase/restore, and reset between presentations. The affected UI journeys cover rejected cached access in Light and Dark, unvalued saving after close, a delayed post-purchase entitlement without a paywall loop, ordinary Free dismissal, successful purchase continuation and direct subscriber pricing. Read the exported paywall and dismissed-result screenshots.

Local verification passed on iPhone 17 Pro (iOS 26.0): the unit/schema suite and affected UI journeys completed with no failures, apart from the existing opt-in skips. Evidence: `/tmp/watch-app-verify/20270102-103940/summary.txt` and `price-paywall-review.jpg`. Inspected Light/Dark paywalls and dismissal results, the successful price result and delayed-verification state; watch artwork, close controls, plan choices and bottom actions remain visible, with no new P0/P1 visual findings.
