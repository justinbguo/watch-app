<<<<<<<< HEAD:docs/decisions/0086-wear-log-cloud-sync.md
# 0086: Cloud sync for wear-log history
========
# 0086: Cloud sync for wear-log history
>>>>>>>> 96f795e (docs: number wear-log sync decision 0086):docs/decisions/0086-wear-log-cloud-sync.md

Date: 2026-12-31
Status: Accepted

## Context

`public.wear_logs` landed in `0002_core_backend_schema.sql` with owner-only RLS, one row per watch per day, and `ON DELETE CASCADE` from `watches`. Collection Log Wear still wrote only to `store.json`. A second device never saw those wears, and a deleted watch left its server wears behind only if they had been uploaded some other way.

## Decision

`CloudSync` copies wear logs with the same offline-first shadows, `updated_at` versions, and column merge as watches.

1. **Shadows.** `LocalStore.sync.wearLogs` holds each row as the server last confirmed it. Older stores that lack the key decode as empty shadows, so existing wears upload on the next sync.
2. **Push after watches.** A wear uploads only after its watch is on the server. Demo collections skip wear uploads, matching watches.
3. **One wear per watch per day.** A unique conflict pulls, then the device adopts the server id for that day. A leftover guest id that another account still holds gets a new id, like watches.
4. **Deletes.** Deleting a watch removes its wears locally. The server cascade removes the matching `wear_logs`. The other device drops both on the next pull.
5. **Photos.** Wrist-shot files travel through `watch-photos` as `<user id>/<file name>`, the same path as watch photos.
6. **Feed link.** `feed_post_id` stays off the CloudSync columns. `FeedSync` still writes it through `log_wear` and `post_wear_to_feed`.

## Consequences

- Messages stay local.
- A store written before this change still opens. Wear history uploads on the next successful sync.
- `SchemaContractTests` checks the synced `wear_logs` columns against the migrations.
