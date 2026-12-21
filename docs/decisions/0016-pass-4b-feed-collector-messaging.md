# 0016. Pass 4B Feed collector messaging

Date: 2026-12-21

## Status

Accepted

## Context

The product brief asks for a Feed inbox and 1:1 collector threads. Pass 4A landed shared primitives so messaging can reuse the same rows, type, and surfaces. Message tables and Supabase Realtime are not in `0001_initial_schema.sql` yet.

## Decision

- Add Codable `MessageThread`, `DirectMessage`, and `MessageWatchContext`, plus `MessageCollector` for opening a thread from a Feed post.
- Keep session state behind `MessagingServing`. `MockMessagingStore` seeds four collector conversations and stays in memory so a later Realtime client can adopt the same methods.
- `openOrCreateThread(for:watchContext:)` reuses a collector thread and updates the attached watch card. Opening a thread clears `unreadCount`. Send trims the body, appends immediately, and updates the inbox preview.
- Feed shows `feed-messages` on the header in locked and unlocked states. Collector posts expose `feed-message-<handle>`. Inbox, thread, watch card, unread dot, and `MessageComposerBar` reuse Pass 4 primitives and `AppTheme` tokens.
- Document the new primitives in `DESIGN.md`. Leave live Realtime, follows, comments, and message report/block in `docs/later.md`.

## Consequences

- Views bind to `AppState` messaging methods, not to a concrete store.
- `WatchAppTests` covers unread counts, `openOrCreateThread`, send, mark-read, Feed watch-context mapping, and Codable round-trips.
- `WatchAppUITests` opens the inbox from a locked Feed and sends a message from Maya Chen's post after unlock.
- Schema contract tests stay unchanged: messaging models are session-only until a migration lands.
