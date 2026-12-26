# 0056: Brand figures, a gift reveal, and a first-run tour

Date: 2026-12-25

## Context

0055 asked the collector to pick a watch, saved it, and offered ways to skip. The pick was slow, the skips lost answers, and nobody was shown how to add a watch. The rescue offer appeared the moment the paywall closed and read as a second paywall.

## Decision

- Ask only for a favorite brand, then show how that brand moved over 1 and 5 years. The figures are placeholders in `BrandInsight`, labeled as samples.
- Save no watch in onboarding. A favorite brand does not mean the collector owns one.
- Require every answer. Remove `Continue without an account`, `Look around with sample watches`, and both skips.
- Render 14 more catalog watches so most brands can show several.
- Reveal the rescue offer as a gift the collector opens. Remove `Continue free`; the `X` stays, and there is no fake deadline.
- Run a four-stop tour after onboarding: Add, camera search, Feed, Profile. The search stop draws the camera, so the tour never triggers the camera permission prompt.
- Edit the cost basis from its own row. The `Add what you paid` step opens the same tray.

## Consequences

- Activation now depends on the tour and the empty state, not on a watch saved for the collector. Watch `tour_finished` against `watch_added`.
- Sign-in is required, but the Apple button is still a local stand-in. App Review guideline 5.1.1 may object to required sign-in and a required age.
- The new renders are AI-generated, and small dial text is not exact.
- Casio, IWC, Jaeger-LeCoultre, and Panerai have one render each.
