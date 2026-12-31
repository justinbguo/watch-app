# 0093: Live iOS collector messaging

Date: 2026-12-31
Status: Accepted

## Context

The inbox shipped on `MockMessagingStore`. Decision 0081 tightened server RLS, report checks, and Realtime publication. The iOS client still kept threads in session memory, so two collectors could not actually message each other.

## Decision

- When Supabase is configured and the launch is not `-UITestMode`, `AppState` uses `LiveMessagingStore`.
- The store writes to `messages.json` first, then calls `open_or_create_thread`, `send_direct_message`, `mark_thread_read`, `toggle_message_reaction`, `get_inbox_threads`, and `get_thread_messages`.
- A failed send stays on the thread as `Couldn't send. Tap to retry.` Pending and failed rows retry on launch, foreground refresh, and that tap.
- `MessagingRealtimeClient` joins Supabase Realtime for `message_threads`, `direct_messages`, and `message_reactions`, then refreshes the inbox. The socket stops when the store stops.
- Blocked collectors leave the inbox. A thread overflow opens a custom pop-up with Report Message and Block User. Report still uses `ReportContentSheet`.
- `WatchContextCard` appears only when a thread already carries `watch_context`.
- Previews, unit tests, and UI tests keep `MockMessagingStore`.
- `-UITestMessagingSendFails` makes mock sends land as failed. Julian Park's seeded thread carries a Speedmaster `watch_context` so the card can be checked.

## Consequences

- Unconfigured and UI-test launches keep the four seeded collector threads. Julian's thread shows the watch card.
- APNs stays in `docs/later.md`.
