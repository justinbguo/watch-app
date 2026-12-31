# 0060: iOS Auth Session Architecture (Apple + Anonymous)

## Context

`SupabaseHTTPClient` had raw `signInAnonymously()` and `signInWithApple(idToken:nonce:)` calls, but the iOS app lacked Keychain session persistence, token refresh, cryptographic Apple nonce generation, and a unified `AuthManager` wired to `AppState`. Development builds also run on a Personal Team without the Sign in with Apple entitlement.

## Decision

1. **Keychain persistence**: `AuthSessionStore.swift` defines `AuthSessionStoring`, `KeychainSessionStore` (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), and `InMemorySessionStore` (used in tests and `-UITestMode`).
2. **Automatic token refresh**: `SupabaseHTTPClient` adds `refreshSession(refreshToken:)`, `signOut()`, proactive refresh within 60 seconds of expiry, and a single retry on HTTP 401.
3. **Nonce + payload boundary**: `AppleSignInNonce` generates a 32-character cryptographic random nonce (`SecRandomCopyBytes`) and its SHA-256 hex digest (`CryptoKit`) for `ASAuthorizationAppleIDRequest.nonce`. `AppleSignInButton` passes `AppleSignInPayload(idToken:nonce:fullName:)`.
4. **Personal Team fallback**: `AppleSignInButton` keeps the local fallback overlay unless `SIGN_IN_WITH_APPLE_ENABLED` is defined. `AuthManager` exchanges live Apple ID tokens with Supabase GoTrue when configured, falls back to an anonymous Supabase session when `SUPABASE_URL`/`SUPABASE_ANON_KEY` are set without an Apple token, and stays local-only when Supabase is unconfigured.

## Consequences

- Sessions persist across app restarts and refresh automatically without logging users out.
- Local-first and `-UITestMode` runs remain unaffected.
- Enabling native Sign in with Apple on a paid Apple Developer team requires only adding the entitlement and defining `SIGN_IN_WITH_APPLE_ENABLED`.
- After a live Apple sign-in, the previous anonymous session is retired through `retire-guest-account`. See `docs/decisions/0087-retire-guest-account.md`.
