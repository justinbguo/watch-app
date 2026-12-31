import Foundation
import Security

extension SupabaseSession {
    /// False only when the token names another hosted project. A local or custom address proves nothing.
    func isIssued(by server: URL) -> Bool {
        struct Claims: Decodable { let iss: String }
        let parts = accessToken.split(separator: ".")
        guard parts.count == 3 else { return true }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let claims = try? JSONDecoder().decode(Claims.self, from: data),
              let issuer = URL(string: claims.iss)?.host, let host = server.host,
              issuer.hasSuffix(".supabase.co"), host.hasSuffix(".supabase.co") else { return true }
        return issuer == host
    }
}

protocol AuthSessionStoring: Sendable {
    func load() -> SupabaseSession?
    func save(_ session: SupabaseSession)
    func clear()
}

/// Persists the Supabase auth session in the iOS Keychain.
struct KeychainSessionStore: AuthSessionStoring {
    private let service: String
    private let account: String

    init(
        service: String = "app.watchcollection.WatchApp.auth",
        account: String = "supabase.session"
    ) {
        self.service = service
        self.account = account
    }

    func load() -> SupabaseSession? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(SupabaseSession.self, from: data)
    }

    func save(_ session: SupabaseSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// Thread-safe in-memory session store for tests and UI test launches.
final class InMemorySessionStore: AuthSessionStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var session: SupabaseSession?

    init(initialSession: SupabaseSession? = nil) {
        self.session = initialSession
    }

    func load() -> SupabaseSession? {
        lock.withLock { session }
    }

    func save(_ session: SupabaseSession) {
        lock.withLock { self.session = session }
    }

    func clear() {
        lock.withLock { self.session = nil }
    }
}
