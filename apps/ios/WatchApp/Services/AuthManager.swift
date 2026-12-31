import Foundation

enum AuthProvider: String, Codable, Equatable, Sendable {
    case apple
    case localFallback = "local_fallback"
}

enum AuthState: Equatable, Sendable {
    case signedOut
    case anonymous(userID: UUID)
    case authenticated(userID: UUID, provider: AuthProvider)

    var isSignedIn: Bool {
        switch self {
        case .signedOut: return false
        case .anonymous, .authenticated: return true
        }
    }

    var isAppleAuthenticated: Bool {
        if case .authenticated(_, .apple) = self { return true }
        return false
    }

    var userID: UUID? {
        switch self {
        case .signedOut: return nil
        case .anonymous(let id), .authenticated(let id, _): return id
        }
    }
}

/// Owns Supabase Auth session lifecycle (anonymous + Sign in with Apple) and Keychain persistence.
/// Falls back cleanly to local-only mode when `SupabaseConfiguration` or Apple entitlement is absent.
@MainActor
final class AuthManager: ObservableObject {
    @Published private(set) var state: AuthState = .signedOut
    @Published private(set) var isBusy = false
    @Published private(set) var lastError: String?
    /// Tells a phone with no signal apart from a rejected sign-in.
    private(set) var lastSessionError: Error?

    let client: SupabaseHTTPClient?
    private let sessionStore: AuthSessionStoring
    private let pendingGuestStore: AuthSessionStoring

    var isRemoteConfigured: Bool { client != nil }

    init(
        client: SupabaseHTTPClient?,
        sessionStore: AuthSessionStoring = KeychainSessionStore(),
        pendingGuestStore: AuthSessionStoring = KeychainSessionStore(account: "supabase.pending-guest")
    ) {
        self.client = client
        self.sessionStore = sessionStore
        self.pendingGuestStore = pendingGuestStore
        if let stored = sessionStore.load() {
            self.state = Self.authState(from: stored)
        }
    }

    static func makeDefault() -> AuthManager {
        if LaunchConfiguration.isUITestMode {
            return AuthManager(client: nil, sessionStore: InMemorySessionStore())
        }
        let store = KeychainSessionStore()
        guard let config = SupabaseConfiguration.current() else {
            return AuthManager(client: nil, sessionStore: store)
        }
        // One server's sign-in means nothing to another, so each keeps its own and switching loses neither.
        let own = store.load().map { $0.isIssued(by: config.url) } == false
            ? KeychainSessionStore(account: "supabase.session.\(config.url.host ?? "")")
            : store
        let client = SupabaseHTTPClient(
            configuration: config,
            initialSession: own.load(),
            onRefresh: { [own] in own.save($0) }
        )
        return AuthManager(
            client: client,
            sessionStore: own,
            pendingGuestStore: KeychainSessionStore(account: "supabase.pending-guest")
        )
    }

    /// Restores a Keychain session (refreshing if expiring) or starts an anonymous Supabase session.
    @discardableResult
    func restoreOrStartAnonymousSession() async -> AuthState {
        guard let client else { return state }
        await client.setRefreshObserver { [sessionStore] in sessionStore.save($0) }
        isBusy = true
        lastError = nil
        lastSessionError = nil
        defer { isBusy = false }

        if let stored = sessionStore.load() {
            await client.setSession(stored)
            if stored.isExpiringSoon() {
                do {
                    let refreshed = try await client.refreshSession(refreshToken: stored.refreshToken)
                    persist(refreshed)
                    await retirePendingGuestIfNeeded()
                    return state
                } catch let error as SupabaseBackendError where [400, 401, 403].contains(error.statusCode) {
                    // The server rejected the token; clear it and start a fresh anonymous session.
                    sessionStore.clear()
                    await client.setSession(nil)
                } catch {
                    // Offline or a server fault. An anonymous account has no other way back in, so keep it.
                    lastError = Self.describe(error)
                    state = Self.authState(from: stored)
                    return state
                }
            } else {
                state = Self.authState(from: stored)
                await retirePendingGuestIfNeeded()
                return state
            }
        }

        do {
            let session = try await client.signInAnonymously()
            persist(session)
        } catch {
            lastError = Self.describe(error)
            lastSessionError = error
            state = .signedOut
        }
        return state
    }

    /// Exchanges an Apple ID token + raw nonce with Supabase GoTrue when available,
    /// or falls back to local/anonymous mode on Personal Team / Simulator builds.
    @discardableResult
    func signInWithApple(payload: AppleSignInPayload) async -> Bool {
        lastError = nil

        guard let client else {
            // Local-first mode (no SUPABASE_URL / SUPABASE_ANON_KEY configured).
            let localID = state.userID ?? UUID()
            state = .authenticated(userID: localID, provider: .localFallback)
            return true
        }

        isBusy = true
        defer { isBusy = false }

        if let idToken = payload.idToken, !idToken.isEmpty,
           let nonce = payload.nonce, !nonce.isEmpty {
            do {
                let guest = await client.currentSession()
                let session = try await client.signInWithApple(idToken: idToken, nonce: nonce)
                persist(session)
                if let guest, guest.isAnonymous, guest.userID != session.userID {
                    pendingGuestStore.save(guest)
                    await retirePendingGuestIfNeeded()
                }
                return true
            } catch {
                lastError = Self.describe(error)
                return false
            }
        }

        // Personal Team / Simulator fallback: no Apple identity token was issued.
        // Ensure at least an anonymous Supabase session exists so backend calls still work.
        if await client.currentSession() == nil {
            _ = await restoreOrStartAnonymousSession()
        }
        return true
    }

    func signOut() async {
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        if let client {
            try? await client.signOut()
        }
        sessionStore.clear()
        pendingGuestStore.clear()
        state = .signedOut
    }

    func deleteAccountAndClearSession() async {
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        if let client, await client.currentSession() != nil {
            try? await client.deleteAccount()
        }
        sessionStore.clear()
        pendingGuestStore.clear()
        state = .signedOut
    }

    /// Guest data already lives on the Apple account after CloudSync. This removes the leftover anonymous user.
    private func retirePendingGuestIfNeeded() async {
        guard let client, let guest = pendingGuestStore.load(), guest.isAnonymous else { return }
        guard case .authenticated = state else { return }
        do {
            try await client.retireGuestAccount(guestAccessToken: guest.accessToken)
            pendingGuestStore.clear()
        } catch {
            // Keep the guest token and retry on the next launch or foreground restore.
        }
    }

    private func persist(_ session: SupabaseSession) {
        sessionStore.save(session)
        state = Self.authState(from: session)
    }

    private static func authState(from session: SupabaseSession) -> AuthState {
        if session.isAnonymous {
            return .anonymous(userID: session.userID)
        }
        return .authenticated(userID: session.userID, provider: .apple)
    }

    private static func describe(_ error: Error) -> String {
        if let backend = error as? SupabaseBackendError {
            return backend.message
        }
        return error.localizedDescription
    }
}
