# 0088: Free holds 10 watches

Date: 2026-12-31
Status: Accepted

## Context

The approved business model raises the Free collection so a collector can log a real box before paying. Paid plans stay unlimited. Demo sample watches still do not count.

## Decision

- Free holds 10 owned watches. Monthly and Annual still have no limit.
- `private.enforce_watch_limit` and `get_my_entitlement_summary` (`watch_limit` / `can_add_watch`, returned by `me-entitlements`) use 10.
- The iOS Free cap is `EntitlementState.Plan.free.watchLimit`. Demo collections stay excluded through `SampleWatchCatalog.ownedWatchCount`.
- Paywall and Profile copy say Free holds 10. Settings shows `Free plan · up to 10 watches`.

This replaces the Free 3-watch cap in decisions 0005, 0017, 0058, 0059, and 0062.

## Consequences

- Collectors who already own 4 to 10 watches on Free can keep them and add until 10.
- The 11th owned watch still opens the paywall. Wishlist Move to Collection still keeps the wishlist item.
- Prices do not change in this decision.
