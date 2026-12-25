# 0051. Coalesce analytics event writes

Date: 2026-12-24

## Status

Accepted.

## Context

`LocalWatchAppService.track` encoded and rewrote all of `store.json` on the main thread for every event. The event list has no cap, so the cost grows with use: 0.5 ms on a new store, 4 ms at 1,000 events, and 19 ms at 5,000 (Debug build, M4 Max simulator).

## Decision

- `track` updates memory at once and schedules one write 1 second later. Events in that window share the write.
- Any data change still writes immediately, and that write includes the waiting events.
- The service flushes waiting events when the app resigns active.
- `identifyWatch` tracks its events on the main actor, where the flush runs.

## Consequences

- A crash can lose up to 1 second of analytics events. It cannot lose collection, wishlist, Feed, or profile data.
- A test that reloads the store to check an event must call `flushPendingEvents()` first.
- The event list still has no cap. Add one when events upload to a server.
