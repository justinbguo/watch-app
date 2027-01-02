import Foundation

/// Structured error returned by TimeBox Edge Functions or Supabase HTTP APIs.
struct SupabaseBackendError: Error, Equatable, Sendable {
    let statusCode: Int
    let code: String
    let message: String
    let requestID: String?
}

struct SupabaseSession: Codable, Equatable, Sendable {
    let accessToken: String
    let refreshToken: String
    let userID: UUID
    let expiresAt: Date?
    let isAnonymous: Bool
    let provider: String?

    init(
        accessToken: String,
        refreshToken: String,
        userID: UUID,
        expiresAt: Date?,
        isAnonymous: Bool = false,
        provider: String? = nil
    ) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.userID = userID
        self.expiresAt = expiresAt
        self.isAnonymous = isAnonymous
        self.provider = provider
    }

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case userID = "user_id"
        case expiresAt = "expires_at"
        case isAnonymous = "is_anonymous"
        case provider
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        accessToken = try container.decode(String.self, forKey: .accessToken)
        refreshToken = try container.decode(String.self, forKey: .refreshToken)
        userID = try container.decode(UUID.self, forKey: .userID)
        expiresAt = try container.decodeIfPresent(Date.self, forKey: .expiresAt)
        isAnonymous = try container.decodeIfPresent(Bool.self, forKey: .isAnonymous) ?? false
        provider = try container.decodeIfPresent(String.self, forKey: .provider)
    }

    func isExpiringSoon(within leeway: TimeInterval = 60, now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt.timeIntervalSince(now) <= leeway
    }
}

struct SignedUploadGrant: Codable, Equatable, Sendable {
    let bucket: String
    let path: String
    let signedURL: String
    let token: String
    let contentType: String

    enum CodingKeys: String, CodingKey {
        case bucket
        case path
        case signedURL = "signed_url"
        case token
        case contentType = "content_type"
    }
}

struct RemoteEntitlementSummary: Codable, Equatable, Sendable {
    let userID: UUID?
    let tier: String
    let plan: String
    let offer: String
    let status: String
    let productID: String?
    let expiresAt: Date?
    let trialEndsAt: Date?
    let source: String?
    let watchLimit: Int?
    let watchCount: Int
    let canAddWatch: Bool?
    let aiScansUsed24h: Int
    let aiScansLimit24h: Int
    let aiScansRemaining24h: Int
    let feedUnlocked: Bool
    let acceptedInvites: Int

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case tier
        case plan
        case offer
        case status
        case productID = "product_id"
        case expiresAt = "expires_at"
        case trialEndsAt = "trial_ends_at"
        case source
        case watchLimit = "watch_limit"
        case watchCount = "owned_watch_count"
        case canAddWatch = "can_add_watch"
        case aiScansUsed24h = "ai_scans_used_24h"
        case aiScansLimit24h = "ai_scans_limit_24h"
        case aiScansRemaining24h = "ai_scans_remaining_24h"
        case feedUnlocked = "feed_unlocked"
        case acceptedInvites = "accepted_invite_count"
    }
}

/// Zero-dependency thin HTTP client for Supabase GoTrue, PostgREST RPCs, Storage, and Edge Functions.
actor SupabaseHTTPClient {
    let configuration: SupabaseConfiguration
    private let session: URLSession
    private var authSession: SupabaseSession?
    private var onRefresh: (@Sendable (SupabaseSession) -> Void)?
    private var refreshTask: Task<SupabaseSession, Error>?
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(
        configuration: SupabaseConfiguration,
        urlSession: URLSession = .shared,
        initialSession: SupabaseSession? = nil,
        onRefresh: (@Sendable (SupabaseSession) -> Void)? = nil
    ) {
        self.configuration = configuration
        self.session = urlSession
        self.authSession = initialSession
        self.onRefresh = onRefresh

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let str = try container.decode(String.self)
            if let date = Self.parseISO8601(str) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO-8601 date: \(str)")
        }
        self.decoder = dec

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc
    }

    func setSession(_ newSession: SupabaseSession?) {
        self.authSession = newSession
    }

    /// Supabase rotates refresh tokens, so a refresh that is not saved locks the account out on the next launch.
    func setRefreshObserver(_ observer: @escaping @Sendable (SupabaseSession) -> Void) {
        onRefresh = observer
    }

    func currentSession() -> SupabaseSession? {
        authSession
    }

    /// Used by signed Storage uploads, which go to an absolute URL rather than a PostgREST path.
    func urlSession() -> URLSession {
        session
    }

    // MARK: - Auth

    private struct AuthResponse: Decodable {
        struct AuthUser: Decodable {
            let id: UUID
            let is_anonymous: Bool?
        }
        let access_token: String
        let refresh_token: String
        let expires_at: Double?
        let user: AuthUser
    }

    func signInAnonymously() async throws -> SupabaseSession {
        let body = Data("{}".utf8)
        let response: AuthResponse = try await send(
            path: "/auth/v1/signup",
            method: "POST",
            body: body,
            requiresAuth: false
        )
        let session = SupabaseSession(
            accessToken: response.access_token,
            refreshToken: response.refresh_token,
            userID: response.user.id,
            expiresAt: response.expires_at.map { Date(timeIntervalSince1970: $0) },
            isAnonymous: response.user.is_anonymous ?? true,
            provider: "anonymous"
        )
        self.authSession = session
        return session
    }

    func signInWithApple(idToken: String, nonce: String) async throws -> SupabaseSession {
        struct ApplePayload: Encodable {
            let provider = "apple"
            let id_token: String
            let nonce: String
        }
        let body = try encoder.encode(ApplePayload(id_token: idToken, nonce: nonce))
        let response: AuthResponse = try await send(
            path: "/auth/v1/token?grant_type=id_token",
            method: "POST",
            body: body,
            requiresAuth: false
        )
        let session = SupabaseSession(
            accessToken: response.access_token,
            refreshToken: response.refresh_token,
            userID: response.user.id,
            expiresAt: response.expires_at.map { Date(timeIntervalSince1970: $0) },
            isAnonymous: response.user.is_anonymous ?? false,
            provider: "apple"
        )
        self.authSession = session
        return session
    }

    func refreshSession(refreshToken: String? = nil) async throws -> SupabaseSession {
        if let existing = refreshTask {
            return try await existing.value
        }
        guard let token = refreshToken ?? authSession?.refreshToken, !token.isEmpty else {
            throw SupabaseBackendError(
                statusCode: 401,
                code: "missing_refresh_token",
                message: "No refresh token available.",
                requestID: nil
            )
        }
        let task = Task<SupabaseSession, Error> {
            struct RefreshPayload: Encodable {
                let refresh_token: String
            }
            let body = try encoder.encode(RefreshPayload(refresh_token: token))
            let response: AuthResponse = try await send(
                path: "/auth/v1/token?grant_type=refresh_token",
                method: "POST",
                body: body,
                requiresAuth: false
            )
            let isAnon = response.user.is_anonymous ?? authSession?.isAnonymous ?? false
            let session = SupabaseSession(
                accessToken: response.access_token,
                refreshToken: response.refresh_token,
                userID: response.user.id,
                expiresAt: response.expires_at.map { Date(timeIntervalSince1970: $0) },
                isAnonymous: isAnon,
                provider: isAnon ? "anonymous" : (authSession?.provider ?? "apple")
            )
            self.authSession = session
            onRefresh?(session)
            return session
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    func signOut() async throws {
        defer { authSession = nil }
        guard authSession != nil else { return }
        _ = try? await sendRaw(
            path: "/auth/v1/logout",
            method: "POST",
            body: nil,
            requiresAuth: true,
            allowRefreshRetry: false
        )
    }

    // MARK: - PostgREST RPC

    func rpc<Params: Encodable, Output: Decodable>(
        _ functionName: String,
        params: Params
    ) async throws -> Output {
        let body = try encoder.encode(params)
        return try await send(
            path: "/rest/v1/rpc/\(functionName)",
            method: "POST",
            body: body,
            requiresAuth: true
        )
    }

    // MARK: - Edge Functions

    func health() async throws -> Int {
        struct HealthResponse: Decodable {
            let status: String
            let catalog_count: Int
        }
        let response: HealthResponse = try await send(
            path: "/functions/v1/health",
            method: "GET",
            body: nil,
            requiresAuth: false
        )
        return response.catalog_count
    }

    func fetchEntitlementSummary() async throws -> RemoteEntitlementSummary {
        try await send(
            path: "/functions/v1/me-entitlements",
            method: "GET",
            body: nil,
            requiresAuth: true
        )
    }

    func createUploadURL(
        bucket: String,
        contentType: String,
        byteSize: Int
    ) async throws -> SignedUploadGrant {
        struct Payload: Encodable {
            let bucket: String
            let content_type: String
            let byte_size: Int
        }
        let body = try encoder.encode(Payload(bucket: bucket, content_type: contentType, byte_size: byteSize))
        return try await send(
            path: "/functions/v1/create-upload-url",
            method: "POST",
            body: body,
            requiresAuth: true
        )
    }

    /// Sends a tight crop of the watch, an optional caseback photo, and the text the phone read on them.
    func identifyWatch(
        imageData: Data,
        dialText: [String] = [],
        casebackImageData: Data? = nil,
        casebackText: [String] = [],
        followUp: ScanFollowUp? = nil
    ) async throws -> ScanResponse {
        struct Payload: Encodable {
            let image_base64: String
            let ocr_text: [String]
            let caseback_image_base64: String?
            let caseback_ocr_text: [String]?
            let follow_up: ScanFollowUp?
        }
        let body = try encoder.encode(Payload(
            image_base64: imageData.base64EncodedString(),
            ocr_text: dialText,
            caseback_image_base64: casebackImageData?.base64EncodedString(),
            caseback_ocr_text: casebackImageData != nil ? casebackText : nil,
            follow_up: followUp
        ))
        return try await send(
            path: "/functions/v1/identify-watch",
            method: "POST",
            body: body,
            requiresAuth: true
        )
    }

    func watchArtwork(scanID: String, modelID: String?) async throws -> ScanArtwork {
        struct Payload: Encodable {
            let scan_id: String
            let model_id: String?
        }
        struct Response: Decodable { let artwork: ScanArtwork }
        let body = try encoder.encode(Payload(scan_id: scanID, model_id: modelID))
        let response: Response = try await send(
            path: "/functions/v1/watch-artwork",
            method: "POST",
            body: body,
            requiresAuth: true
        )
        return response.artwork
    }

    func recordScanFeedback(_ feedback: ScanFeedback) async throws {
        _ = try await sendRaw(
            path: "/rest/v1/rpc/record_scan_feedback",
            method: "POST",
            body: try encoder.encode(feedback),
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func recordScanReference(scanID: String, reference: String, source: ReferenceSource, modelID: String?) async throws {
        struct Payload: Encodable {
            let p_scan_id: String
            let p_reference: String
            let p_source: ReferenceSource
            let p_model_id: String?
        }
        _ = try await sendRaw(
            path: "/rest/v1/rpc/record_scan_reference",
            method: "POST",
            body: try encoder.encode(Payload(p_scan_id: scanID, p_reference: reference, p_source: source, p_model_id: modelID)),
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func watchPrice(_ ticket: PriceTicket) async throws -> PriceAnswer {
        try await send(
            path: "/functions/v1/watch-price",
            method: "POST",
            body: try encoder.encode(ticket),
            requiresAuth: true
        )
    }

    func deleteAccount() async throws {
        struct Payload: Encodable { let confirm = "DELETE" }
        struct Response: Decodable { let deleted: Bool }
        let body = try encoder.encode(Payload())
        let _: Response = try await send(
            path: "/functions/v1/delete-account",
            method: "POST",
            body: body,
            requiresAuth: true
        )
        authSession = nil
    }

    /// Deletes the leftover anonymous account after guest data has moved to this session.
    func retireGuestAccount(guestAccessToken: String) async throws {
        struct Payload: Encodable { let guest_access_token: String }
        struct Response: Decodable { let retired: Bool }
        let body = try encoder.encode(Payload(guest_access_token: guestAccessToken))
        let _: Response = try await send(
            path: "/functions/v1/retire-guest-account",
            method: "POST",
            body: body,
            requiresAuth: true
        )
    }

    // MARK: - Transport

    private func send<Output: Decodable>(
        path: String,
        method: String,
        body: Data?,
        requiresAuth: Bool
    ) async throws -> Output {
        let data = try await sendRaw(
            path: path,
            method: method,
            body: body,
            requiresAuth: requiresAuth,
            allowRefreshRetry: true
        )
        return try decoder.decode(Output.self, from: data)
    }

    func sendRaw(
        path: String,
        method: String,
        body: Data?,
        requiresAuth: Bool,
        allowRefreshRetry: Bool,
        headers: [String: String] = [:]
    ) async throws -> Data {
        if requiresAuth,
           allowRefreshRetry,
           let current = authSession,
           current.isExpiringSoon(),
           !current.refreshToken.isEmpty {
            _ = try? await refreshSession(refreshToken: current.refreshToken)
        }

        guard let url = URL(string: path, relativeTo: configuration.url)?.absoluteURL else {
            throw SupabaseBackendError(
                statusCode: 0,
                code: "invalid_url",
                message: "Could not construct endpoint URL for \(path).",
                requestID: nil
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(configuration.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        var sentToken: String?
        if requiresAuth {
            guard let token = authSession?.accessToken else {
                throw SupabaseBackendError(
                    statusCode: 401,
                    code: "unauthorized",
                    message: "No active Supabase session.",
                    requestID: nil
                )
            }
            sentToken = token
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SupabaseBackendError(
                statusCode: 0,
                code: "invalid_response",
                message: "Non-HTTP response received.",
                requestID: nil
            )
        }

        if http.statusCode == 401,
           requiresAuth,
           allowRefreshRetry,
           let refreshToken = authSession?.refreshToken,
           !refreshToken.isEmpty {
            // Skip refreshing again if a concurrent request already rotated the session.
            if authSession?.accessToken == sentToken {
                _ = try await refreshSession(refreshToken: refreshToken)
            }
            return try await sendRaw(
                path: path,
                method: method,
                body: body,
                requiresAuth: requiresAuth,
                allowRefreshRetry: false,
                headers: headers
            )
        }

        if !(200..<300).contains(http.statusCode) {
            throw Self.parseError(data: data, statusCode: http.statusCode, headers: http.allHeaderFields)
        }

        return data
    }

    private static func parseError(
        data: Data,
        statusCode: Int,
        headers: [AnyHashable: Any]
    ) -> SupabaseBackendError {
        let requestID = headers["x-request-id"] as? String
            ?? headers["X-Request-Id"] as? String
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let envelope = json["error"] as? [String: Any] {
                return SupabaseBackendError(
                    statusCode: statusCode,
                    code: (envelope["code"] as? String) ?? "http_\(statusCode)",
                    message: (envelope["message"] as? String) ?? "Request failed.",
                    requestID: (envelope["request_id"] as? String) ?? requestID
                )
            }
            let message = (json["message"] as? String)
                ?? (json["msg"] as? String)
                ?? (json["error_description"] as? String)
                ?? "Request failed."
            let code = (json["code"] as? String) ?? "http_\(statusCode)"
            return SupabaseBackendError(statusCode: statusCode, code: code, message: message, requestID: requestID)
        }
        return SupabaseBackendError(
            statusCode: statusCode,
            code: "http_\(statusCode)",
            message: String(data: data, encoding: .utf8) ?? "Request failed.",
            requestID: requestID
        )
    }

    static func parseISO8601(_ raw: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) { return date }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: raw)
    }
}
