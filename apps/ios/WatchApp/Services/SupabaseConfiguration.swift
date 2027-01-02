import Foundation

/// Runtime Supabase connection configuration for the iOS client.
/// Never accepts a `service_role` key; refuses misconfigured client builds.
struct SupabaseConfiguration: Equatable, Sendable {
    let url: URL
    let anonKey: String

    init?(urlString: String?, anonKey: String?) {
        guard let rawURL = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawURL.isEmpty,
              let parsed = URL(string: rawURL),
              let scheme = parsed.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              parsed.host != nil else {
            return nil
        }

        guard let rawKey = anonKey?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawKey.isEmpty,
              !Self.isServiceRoleKey(rawKey) else {
            return nil
        }

        self.url = parsed
        self.anonKey = rawKey
    }

    /// Resolves configuration from environment or Info.plist.
    /// Tests never inherit a developer's bundled backend connection.
    /// Returns `nil` in XCTest, `-UITestMode`, or when unconfigured.
    static func current(
        processInfo: ProcessInfo = .processInfo,
        bundle: Bundle = .main
    ) -> SupabaseConfiguration? {
        if processInfo.arguments.contains("-UITestMode") || NSClassFromString("XCTestCase") != nil {
            return nil
        }
        let env = processInfo.environment
        let info = bundle.infoDictionary ?? [:]
        let urlString = env["SUPABASE_URL"] ?? (info["SUPABASE_URL"] as? String)
        let anonKey = env["SUPABASE_ANON_KEY"] ?? (info["SUPABASE_ANON_KEY"] as? String)
        return SupabaseConfiguration(urlString: urlString, anonKey: anonKey)
    }

    #if DEBUG
    /// Which project this build talks to. A build once scanned against the old one without anybody noticing.
    var serverName: String {
        let host = url.host ?? url.absoluteString
        return ["ofirhdvlwcmyiviuasmz": "timebox-staging", "wpnhoaslhmiypzmyyhlf": "timebox-app"][host.components(separatedBy: ".")[0]] ?? host
    }
    #endif

    /// Guards against shipping a Supabase `service_role` secret key in a client bundle.
    static func isServiceRoleKey(_ token: String) -> Bool {
        if token.hasPrefix("sb_secret_") {
            return true
        }
        let segments = token.split(separator: ".")
        guard segments.count == 3 else { return false }
        var payload = String(segments[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 {
            payload.append("=")
        }
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let role = json["role"] as? String else {
            return false
        }
        return role.lowercased() == "service_role"
    }
}
