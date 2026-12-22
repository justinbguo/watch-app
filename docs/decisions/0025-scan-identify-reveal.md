# 0025. Shared scan identify and result reveal

Date: 2026-12-22

## Status

Accepted

## Context

Onboarding used a three-screen mock scan: Try this watch, a vertical scan sweep, and a result with a sparkline and tall spec tiles. Add Watch used a separate Building your collection loader, then Confirm Watch. A physical iPhone 17 pass also found a visible scroll bar on the result screen, mismatched attribute type, airy stat cards, and a cropped Reverso hero.

This work builds on the onboarding layout containment in `docs/decisions/0024-onboarding-layout-containment.md`.

## Decision

- Put Try Identify, Identifying, and Result Reveal in shared scan views so onboarding and Add Watch use the same identifying and reveal feel. The types live with the existing scan sources so the generated Xcode project stays in sync.
- Identifying lasts about 2.4 seconds: compact thumbnail header, chart-slot emerald shimmer, and three sequential step rows with light haptics.
- Result Reveal rolls the market value up over 0.65 seconds, draws the price-history chart in the shimmer slot, and uses compact 15 pt attribute pills with matched Helvetica / JetBrains Mono weight.
- Scan heroes scale to fit so tall watches keep the full dial, case, and strap.
- Add Watch identifying advances to Result Reveal, then Confirm Watch. Matched identity stays read-only; Purchase price and Notes stay editable.
- Every `ScrollView` and `List` hides visible scroll indicators. That rule lives in `DESIGN.md` and the design-and-engineering rule.

## Consequences

- `WatchAppTests` grows from 133 to 141 with scan progression, odometer bounds, layout tokens, attribute facts, Add Watch result staging, and a source scan that every scroll surface hides indicators.
- Confirm Watch UI journeys tap `scan-result-continue` after catalog identification.
