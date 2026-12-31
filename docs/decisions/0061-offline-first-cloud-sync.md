# 0061: Offline-first cloud sync for Collection, Wishlist, and Profile

## Context

The app wrote only to `store.json`. The backend (0059) and auth sessions (0060) existed, but nothing moved data between them. TB-15 asks for instant UI, background sync, and a cache that is safe under conflicts.

## Decision

`LocalWatchAppService` stays the only store the UI reads and writes. `CloudSync` copies it to and from Supabase when `SupabaseConfiguration.current()` is set. Without a configuration, and in `-UITestMode`, it never starts.

1. **Shadows instead of a mutation queue.** `LocalStore.sync` keeps each row as the server last confirmed it. A row that differs from its shadow is waiting to upload. The shadows are saved in the same file as the data, so an edit survives a crash, and a wiped store cannot read as a mass deletion.
2. **`updated_at` is the version.** Updates and deletes filter on the last confirmed `updated_at`. No match means another device wrote first, so sync pulls, merges, and tries again. This needs no migration.
3. **Three-way merge by column.** A column changed on one side takes that side. If both sides changed it, the device that syncs last wins. An edit beats a delete from the other side.
4. **First sync of a profile.** Sign-up creates the `profiles` and `user_settings` rows. If the server row was never edited, onboarding answers win. If it was, the server wins, because the collector is returning.
5. **Accounts.** Guest data moves to the Apple account the guest signs in to. Rows whose ids the guest account still holds get new ids. Data owned by an Apple account never uploads to another account: a guest session pauses sync, and a different Apple account replaces the local data.
6. **Photos.** Files go to `watch-photos` and `avatars` as `<user id>/<file name>`, before the row that names them.

A sync runs at launch, on foreground, 1 second after an edit, and when the app enters the background. Network failures retry after 5 seconds, doubling to 5 minutes. Rows the server refuses stay on the device and wait for the next launch or foreground.

## Synced columns

`SyncTables` lists them. `SchemaContractTests` checks each one against the migrations. `invite_code`, `feed_unlocked_at`, and onboarding progress do not travel through `CloudSync`. `FeedSync` owns the invite gate and Social Feed; see `docs/decisions/0063-social-feed-sync-uploads-and-referrals.md`. Wear-log history syncs through `CloudSync`; see `docs/decisions/0088-wear-log-cloud-sync.md`. Collector messages sync through `LiveMessagingStore`; see `docs/decisions/0093-live-ios-messaging.md`.

## Consequences

- The server enforces the Free cap from `entitlements`, which only Superwall webhooks write. iOS now purchases through StoreKit 2 and refreshes `me-entitlements`; a paid watch still stays on the device until the webhook records the entitlement. See `docs/decisions/0062-storekit-entitlement-sync.md`.
- A handle another collector owns reverts to the last confirmed handle. The other profile edits still save.
- After an Apple sign-in, `retire-guest-account` deletes the leftover anonymous user so those rows leave the leaderboard. See `docs/decisions/0087-retire-guest-account.md`.
- Switching Apple accounts drops edits the first account never uploaded.
- `AuthManager` now saves every refreshed token, and keeps the session when a refresh fails offline. Before this, either case could lock a guest out of their data.
