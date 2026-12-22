# 0027. Paywall, reminders, and Share your collection polish

Date: 2026-12-22

## Status

Accepted

## Context

A physical iPhone 17 walkthrough found three surfaces that failed the TimeBox critique. The primary paywall close control sat against the status bar, wear-history copy survived Pass 5A, the three-watch hero stayed tiny, `Billed $119.88/year` wrapped, and Restore / Terms / Privacy sprawled under the trial CTA. The reminders pop-up stretched into a tall card with a `Spacer()` void. Share your collection left a small watch in empty space, kept a stray `Collection` label, and wrapped Hide values / Share icons in circular wells.

## Decision

- Pin the primary paywall `X` below the safe area, fan a larger Speedmaster / Submariner / Santos hero, keep billed annual copy on one line, and make `Start 7-day free trial` the bottom CTA. Renewal text and `Restore Purchases · Terms · Privacy` sit underneath as compact 11 pt footer copy. `PaywallCopy` is the source of truth and no longer mentions wear history.
- Make compact `CustomPopupOverlay` cards hug their content. Full cards stay full-height for multi-step flows and inset below the status bar. Reminders, legal, redeem, report, and Share your collection stay compact. Keep the overlay as a `ZStack` of backdrop plus card; do not wrap it in a `GeometryReader` or outer `ignoresSafeArea()`. Put the overlay accessibility identifier on a non-interactive marker instead of the `ZStack`, so child identifiers stay intact. Attach tab-root pop-ups outside the hidden navigation bar, and keep full-card sheet navigation bars visible.
- Redesign the reminders card around a mini TimeBox alert preview, a one-sentence subtitle, `Enable reminders`, and `Not now`.
- Redesign `CollectionShareCardView` with a clean TimeBox / value / count header, generously scaled watches, centered names and values, a subtle emerald tint, and no `Collection` footer. Hide values and Share sit tightly under the preview.
- Render a bare SF Symbol on every icon-plus-label Soft Enamel button. Circular icon wells are gone.

## Consequences

- `WatchAppTests` grows to 136 with paywall / reminder copy coverage in `PricingCatalogTests` plus layout-token and bare-icon coverage, on top of the 133 tests already on `main`.
- `WatchAppUITests` still walks the paywall, reminders dismiss, and share pop-up through the existing identifiers.
- Later paywall or share work should keep compact cards content-hugging and keep button icons bare.
