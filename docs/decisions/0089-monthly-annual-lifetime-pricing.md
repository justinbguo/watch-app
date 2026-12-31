# 0089: Monthly, Annual, and Lifetime pricing

Date: 2026-12-31
Status: Accepted

## Context

The approved business model replaces the old Annual `$119.88` / Monthly `$19.99` catalog. Collectors buy live prices first. Unlimited watches are a bonus. Price alerts and Timegrapher are not shipped, so the paywall does not sell them.

## Decision

- Monthly is `$9.99/mo`, a quiet anchor with no free trial.
- Annual is `$49.99/year` (`$4.16/mo`) with a `Save 58%` pill, pre-selected, and a 7-day free trial. The trial timeline captions stay on one line and keep a gap above the sticky trial CTA on short phones.
- Lifetime is a `$149.99` non-consumable. Restore Purchases restores it. It stays paid with a null expiry until a refund or revoke. Settings hides the Upgrade pill on Lifetime.
- The rescue offer is 50% off the first Annual year: `$24.99/year` (`$2.08/mo`).
- Placeholder App Store product IDs: `watchapp.standard.monthly`, `watchapp.standard.annual`, `watchapp.standard.annual.rescue`, `watchapp.standard.lifetime`.
- The tester-only Premium product leaves `PricingCatalog`. Old local stores can still decode `premiumAnnual`.

This replaces the prices in decisions 0005, 0008, and 0062.

## Consequences

- Justin must create the four product IDs in App Store Connect before a production purchase can succeed.
- Superwall maps `watchapp.standard.lifetime` through `non_renewing_purchase`, and `refund` / `revoke` write Free.
