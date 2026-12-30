# 0075: An idle app does nothing

Status: accepted December 30, 2026. Extends 0053, 0061 and 0063.

The app stuttered on a phone connected to a server. UI tests run without a server, so they never showed it.

## Causes

- **An endless Feed sync.** A sync recorded `feed_sync_completed`. Saving that event told the syncs that local data had changed, so the next sync started a second later. Each pass redrew all five mounted tabs.
- **A redraw on every scroll frame.** `AppTour` published the Add button's position as Collection scrolled, even with no tour open. `RootTabView` observes the tour.

## Decision

- Saving analytics events writes the store and tells no one. Only edits start a sync.
- A finished sync publishes only values that changed. New photo files replace `AppState.watchPhoto`, which is the one push that redraws every watch picture.
- `FeedSync` runs at launch, on return to the app, 1 second after an edit, and when the Feed tab opens if the last sync is over 30 seconds old. The loop used to hide the need for that last one.
- An edit made during a Feed sync starts another when it ends.
- Failed Feed syncs retry after 5 seconds, doubling to 5 minutes, like `CloudSync`.
- `AppTour` publishes positions only while a stop is open.
- Price and post-age formatters are built once.

## Evidence

iPhone 17 on staging, Debug build, before the fix, 30 seconds untouched: the main thread was busy for about 57 ms every 2.3 seconds. A 120 Hz frame lasts 8 ms. After the fix, the same phone's event log shows two Feed syncs at launch, then one in the next 111 seconds, while a person used the app. The old rate would have been about 48. The profiler could not attach after the fix, so the freeze length has no after number.

Simulator against a local Supabase, 5 runs each, median:

| | Before | After |
|---|---|---|
| Feed syncs in an idle minute (Release) | 29 | 0 |
| Requests in an idle minute (Release) | 143 | 0 |
| App CPU in an idle minute (Release) | 1.67 s | 0 s |
| Main thread busy in about 19 s of taps and scrolls (Debug) | 2,258 ms (1,983 to 2,568) | 1,748 ms (1,562 to 2,086) |

The app still synced at launch in the after runs.

`perf-idle.sh` and `perf-drive.sh` in `.cursor/skills/verify-watch-app/scripts/` repeat the simulator numbers.

## Limits

- Every edit still redraws all five tabs, because they share one `AppState`.
- Analytics events are never trimmed, and nothing uploads them yet.
