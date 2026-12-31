# 0082: Retire the anonymous account after Sign in with Apple

Date: 2026-12-31
Status: Accepted

## Context

Guest use starts an anonymous Supabase session. Sign in with Apple creates a second user. TB-15 copies the guest's local data onto that Apple account, but the anonymous user's server rows stayed behind. A guest who had added watches could still appear on the leaderboard under the leftover profile.

## Decision

`retire-guest-account` is a JWT-verified Edge Function. The Apple session posts the previous guest access token. The function checks that the caller is not anonymous, that the token belongs to an anonymous user, and that the two ids differ. It then purges that guest's Storage folders and deletes the anonymous `auth.users` row. Profile, watches, and leaderboard totals cascade.

iOS keeps the guest session in Keychain until the function succeeds, and retries on the next restore if the first call fails. Local-only and Personal Team fallbacks skip the call.

Identity linking would keep the same user id. This product already migrates guest data onto a new Apple account, so cleanup is the matching server step.

## Consequences

- A guest who never signs in with Apple keeps their anonymous account.
- A failed retire leaves the guest rows until the next successful retry. The Apple account still holds the migrated collection.
- `verify-functions.sh` creates a guest with a watch, signs in a confirmed email user as the Apple stand-in, retires the guest, and checks that the profile, watch, and leaderboard row are gone.
