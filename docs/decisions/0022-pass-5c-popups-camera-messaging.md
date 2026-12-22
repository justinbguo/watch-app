# 0022. Pass 5C custom pop-ups, camera-first Add Watch, and general Messaging

Date: 2026-12-22

## Status

Accepted

## Context

Pass 5B introduced `CustomPopupOverlay` for Share your collection, but Add Watch, Wishlist, Feed, Profile, paywall, and legal surfaces still used native sheets. Add Watch opened a catalog first. The All catalog tab mixed every brand in one grid. The Building your collection identify step was a cramped dotted list. Messaging threads were pinned to a single watch, and Message controls carried a green porcelain well.

## Decision

- Replace every in-app `.sheet` and `.fullScreenCover` with `CustomPopupOverlay`. Compact cards host short prompts. Full cards host multi-step flows. Both use `AppTheme.Motion.reveal` / `snappy`, a dimmed backdrop, drag-down or tap-outside dismiss, and a close `×`. Paywall stays non-dismissable from the backdrop. Keep `ShareLink`, `PhotosPicker`, alerts, and confirmation dialogs where iOS requires the system surface.
- Open Add Watch on a camera viewfinder. Device builds show a live preview and shutter. Simulator builds show a sample-watch capture with shutter, next-sample, and photo library. Search and Scroll catalog stay one tap away. Confirm Watch still keeps matched Brand, Model, Reference, and Estimated value read-only.
- When the catalog All tab is selected, group line cards by brand with Helvetica Bold section headers and generously scaled transparent watch PNGs.
- Redesign Building your collection around a large watch or photo, one current-step headline, and a compact progress track.
- Make Messaging collector-to-collector. Threads no longer require a watch context card. Keep `watch_context` and reaction decoding backward-compatible. Add conversation starters, tap-to-react emoji, rounded bubbles, and a white-with-shadow composer. Message buttons use a neutral Soft Enamel well instead of the green porcelain well.

## Consequences

- `WatchAppTests` grows to 130 with camera-first flow, All-tab brand grouping, custom pop-up styles, general Messaging threads, reactions, and legacy decode coverage.
- `WatchAppUITests` grows to 23 with camera-first Add Watch switching to Search and Scroll catalog.
- Later work can persist messages in `store.json` or Supabase without restoring native sheets or watch-tied thread chrome.
