# 0081: Live messaging RLS, reports, and Realtime

Date: 2026-12-31
Status: Accepted

## Context

`0002_core_backend_schema.sql` already created `message_threads`, `direct_messages`, and `message_reactions`, published messages to Realtime, and limited reads to thread participants who are not blocked. `0003_domain_rpcs.sql` added `open_or_create_thread`, `send_direct_message`, `mark_thread_read`, `toggle_message_reaction`, and `get_inbox_threads`. Reaction UPDATE and DELETE policies still checked only `user_id`. Clients could insert messages and reactions on the tables directly. `content_reports` accepted any target id. `message_threads` was missing from `supabase_realtime`, so inbox unread counts could not stream. Decision 0059 already asked for that publication.

## Decision

`0017_live_messaging.sql` keeps the existing tables and tightens access:

- `can_access_thread` is the single participant-and-not-blocked check for thread, message, and reaction policies.
- Direct `INSERT` on `direct_messages` and direct writes on `message_reactions` are revoked. Sends and reactions go through the RPCs, which re-check the same helper.
- `get_inbox_threads` hides a blocked peer. `get_thread_messages` returns a thread's lines and reaction map to a participant.
- `can_report_target` lets a collector report a visible post, comment, message, or profile, and refuses self-reports and unseen rows.
- `message_threads`, `direct_messages`, and `message_reactions` use `REPLICA IDENTITY FULL` and sit on `supabase_realtime`.

The iOS client is `LiveMessagingStore`. `-UITestMode` and unconfigured builds keep `MockMessagingStore`. See `docs/decisions/0093-live-ios-messaging.md`.

## Consequences

- A blocked collector cannot read, send, or react, and the thread leaves both inboxes.
- Report and block for posts, comments, and DMs have a server check, not only a client filter.
- pgTAP coverage lives in `supabase/tests/12_live_messaging.sql`.
