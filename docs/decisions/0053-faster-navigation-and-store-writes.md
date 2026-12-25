# 0053. Faster navigation and store writes

Date: 2026-12-25

## Status

Accepted.

## Context

Tab switches and pushes blocked the main thread for 30–120 ms each. Profiling (Release simulator build) showed three causes:

- Each tab tap re-ran the hidden Collection body, which rebuilt the portfolio series several times. Most of the sampled work.
- Every photo view read the file from disk on each render.
- Every data write encoded and wrote all of `store.json` on the main thread.

The app also cross-faded tabs over 0.28 s with a spring.

## Decision

- `PortfolioAggregator` builds each watch's series in one pass. `AppState` caches totals, latest values, and series per range, and clears them when watches or valuations change.
- `AppState.publish` skips assignments whose value is equal, so `refresh()` does not invalidate views that did not change.
- Tabs swap without animation. Only the selection pill animates. Tab roots are `Equatable` so the hidden tabs do not re-render on every tap.
- `PhotoCache` decodes photos once at 1,400 px and keeps them in an `NSCache`. `LocalWatchAppService` keeps photo bytes in an `NSCache` too. Deleting an account clears both.
- `LocalWatchAppService` writes `store.json` on a serial utility queue. `flushPendingEvents()` and account wipes wait for that queue, so a reload and a delete always see the last write.

## Consequences

- Measured in a Release simulator build on one Mac: refresh about 60 ms to 0.3 ms, tab taps about 30–60 ms to 20–30 ms, pushes 77–120 ms to 40–77 ms. Most remaining time is SwiftUI drawing. These numbers are not device numbers.
- A save now finishes after the call returns. A test that reads `store.json` right after a write must call `flushPendingEvents()` first.
- Cold start still runs the 4.5 s splash. Shortening it is a product call and is not part of this change.
