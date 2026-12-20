# 0004. Data-driven onboarding and bundled watch assets

Date: 2026-12-20

## Status

Accepted

## Context

Segment 1 made `WatchArtworkView` asset-ready and left onboarding as a hardcoded switch over three questions. Collectors need real seed-watch visuals, a longer question set, and a sequence that can grow without rewriting the flow view.

## Decision

- Bundle six 768×768 transparent collectible PNGs in `Assets.xcassets` under the names `WatchArtworkView` already resolves: `watch-<catalog-slug>`.
- `WatchArtworkAsset` matches catalog id, brand and model, reference, feed watch name, and unique artwork style so Onboarding, Collection, Watch Detail, Wishlist, and Feed all show the same PNG.
- `OnboardingFlow` is the source of truth for step order. Each `OnboardingStep` declares its kind: hook, question, validation, personalizing, add watch, building, aha, paywall, or done.
- Required collector questions include frustrations, buy location, buy frequency, and yearly collect target, alongside the existing count, price range, and makers questions.
- Validation slides and the `Personalizing your experience` stages read `OnboardingAnswers`. Answers persist on `OnboardingState` in the local JSON store. Older stores that only have the Segment 1 answer fields still decode.
- `-UITestMode` shortens personalizing and identification timing so UI tests stay deterministic. Pass 2B holds personalizing for about 900 ms in UI tests and about 3.8 seconds in normal runs.

## Consequences

- New questions or validation slides are added by editing `OnboardingFlow.steps` and the answer mapping, not by extending a view switch.
- `WatchAppTests` covers flow order, validation copy, answer persistence, and bundled asset loading.
- `WatchAppUITests` walks the full question, validation, and personalizing path before the first-watch aha moment.
