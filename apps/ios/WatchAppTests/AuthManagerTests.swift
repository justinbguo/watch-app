import XCTest
@testable import WatchApp

final class AuthManagerTests: XCTestCase {
    // MARK: - Nonce

    func testAppleSignInNonceGeneratesUniqueStringsAndSHA256Hex() {
        let first = AppleSignInNonce.random(length: 32)
        let second = AppleSignInNonce.random(length: 32)
        XCTAssertEqual(first.count, 32)
        XCTAssertEqual(second.count, 32)
        XCTAssertNotEqual(first, second)

        // Known SHA-256 test vector for "abc".
        XCTAssertEqual(
            AppleSignInNonce.sha256("abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
    }

    // MARK: - Session Expiry

    func testSessionExpiringSoonDetection() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let expiring = SupabaseSession(
            accessToken: "a",
            refreshToken: "r",
            userID: UUID(),
            expiresAt: now.addingTimeInterval(30)
        )
        let fresh = SupabaseSession(
            accessToken: "a",
            refreshToken: "r",
            userID: UUID(),
            expiresAt: now.addingTimeInterval(3_600)
        )
        XCTAssertTrue(expiring.isExpiringSoon(within: 60, now: now))
        XCTAssertFalse(fresh.isExpiringSoon(within: 60, now: now))
    }

    // MARK: - AuthManager Flows

    @MainActor
    func testRestoreStartsAnonymousSessionWhenStoreEmpty() async throws {
        let userID = UUID()
        let (client, store) = try makeMockClient { request in
            if request.url?.path == "/auth/v1/signup" {
                let json = """
                {"access_token":"anon_tok","refresh_token":"anon_ref","expires_at":\(Date().timeIntervalSince1970 + 3600),"user":{"id":"\(userID.uuidString)","is_anonymous":true}}
                """
                return (200, Data(json.utf8))
            }
            return (404, Data())
        }

        let manager = AuthManager(
            client: client,
            sessionStore: store,
            pendingGuestStore: InMemorySessionStore()
        )
        let state = await manager.restoreOrStartAnonymousSession()

        XCTAssertEqual(state, .anonymous(userID: userID))
        XCTAssertEqual(store.load()?.accessToken, "anon_tok")
        XCTAssertEqual(store.load()?.isAnonymous, true)
    }

    @MainActor
    func testRestoreRefreshesExpiringSession() async throws {
        let userID = UUID()
        let expiredSession = SupabaseSession(
            accessToken: "old_tok",
            refreshToken: "old_ref",
            userID: userID,
            expiresAt: Date().addingTimeInterval(-10),
            isAnonymous: false,
            provider: "apple"
        )
        let (client, store) = try makeMockClient(initialSession: expiredSession) { request in
            if request.url?.path == "/auth/v1/token",
               request.url?.query == "grant_type=refresh_token" {
                let json = """
                {"access_token":"new_tok","refresh_token":"new_ref","expires_at":\(Date().timeIntervalSince1970 + 3600),"user":{"id":"\(userID.uuidString)","is_anonymous":false}}
                """
                return (200, Data(json.utf8))
            }
            return (404, Data())
        }

        let manager = AuthManager(
            client: client,
            sessionStore: store,
            pendingGuestStore: InMemorySessionStore()
        )
        let state = await manager.restoreOrStartAnonymousSession()

        XCTAssertEqual(state, .authenticated(userID: userID, provider: .apple))
        XCTAssertEqual(store.load()?.accessToken, "new_tok")
        XCTAssertEqual(store.load()?.refreshToken, "new_ref")
    }

    @MainActor
    func testAServerFaultDuringRefreshKeepsTheSession() async throws {
        let stored = SupabaseSession(
            accessToken: "old_tok",
            refreshToken: "old_ref",
            userID: UUID(),
            expiresAt: Date().addingTimeInterval(-10),
            isAnonymous: true
        )
        let (client, store) = try makeMockClient(initialSession: stored) { _ in (503, Data()) }
        let state = await AuthManager(
            client: client,
            sessionStore: store,
            pendingGuestStore: InMemorySessionStore()
        ).restoreOrStartAnonymousSession()
        XCTAssertEqual(state, .anonymous(userID: stored.userID))
        XCTAssertEqual(store.load()?.refreshToken, "old_ref")
    }

    @MainActor
    func testARefreshInsideTheClientReachesTheSessionStore() async throws {
        let userID = UUID()
        let stored = SupabaseSession(
            accessToken: "old_tok",
            refreshToken: "old_ref",
            userID: userID,
            expiresAt: Date().addingTimeInterval(3_600)
        )
        let (client, store) = try makeMockClient(initialSession: stored) { _ in
            let json = """
            {"access_token":"new_tok","refresh_token":"new_ref","expires_at":\(Date().timeIntervalSince1970 + 3600),"user":{"id":"\(userID.uuidString)"}}
            """
            return (200, Data(json.utf8))
        }
        await AuthManager(
            client: client,
            sessionStore: store,
            pendingGuestStore: InMemorySessionStore()
        ).restoreOrStartAnonymousSession()
        _ = try await client.refreshSession()
        XCTAssertEqual(store.load()?.refreshToken, "new_ref")
    }

    @MainActor
    func testSignInWithAppleExchangesIDTokenAndPersistsSession() async throws {
        let userID = UUID()
        let (client, store) = try makeMockClient { request in
            if request.url?.path == "/auth/v1/token",
               request.url?.query == "grant_type=id_token" {
                let json = """
                {"access_token":"apple_tok","refresh_token":"apple_ref","expires_at":\(Date().timeIntervalSince1970 + 3600),"user":{"id":"\(userID.uuidString)","is_anonymous":false}}
                """
                return (200, Data(json.utf8))
            }
            return (404, Data())
        }

        let manager = AuthManager(
            client: client,
            sessionStore: store,
            pendingGuestStore: InMemorySessionStore()
        )
        let ok = await manager.signInWithApple(
            payload: AppleSignInPayload(idToken: "jwt.apple.token", nonce: "raw-nonce", fullName: "Sam Lee")
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(manager.state, .authenticated(userID: userID, provider: .apple))
        XCTAssertEqual(store.load()?.accessToken, "apple_tok")
    }

    @MainActor
    func testAppleSignInRetiresThePreviousAnonymousAccount() async throws {
        let guestID = UUID()
        let appleID = UUID()
        var retiredToken: String?
        let guestSession = SupabaseSession(
            accessToken: "guest_tok",
            refreshToken: "guest_ref",
            userID: guestID,
            expiresAt: Date().addingTimeInterval(3600),
            isAnonymous: true,
            provider: "anonymous"
        )
        let pending = InMemorySessionStore()
        let (client, store) = try makeMockClient(initialSession: guestSession) { request in
            if request.url?.path == "/auth/v1/token",
               request.url?.query == "grant_type=id_token" {
                let json = """
                {"access_token":"apple_tok","refresh_token":"apple_ref","expires_at":\(Date().timeIntervalSince1970 + 3600),"user":{"id":"\(appleID.uuidString)","is_anonymous":false}}
                """
                return (200, Data(json.utf8))
            }
            if request.url?.path == "/functions/v1/retire-guest-account" {
                if let body = Self.body(of: request),
                   let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                    retiredToken = json["guest_access_token"] as? String
                }
                return (200, Data(#"{"retired":true,"purged_files":0}"#.utf8))
            }
            return (404, Data())
        }

        let manager = AuthManager(client: client, sessionStore: store, pendingGuestStore: pending)
        store.save(guestSession)
        let ok = await manager.signInWithApple(
            payload: AppleSignInPayload(idToken: "jwt.apple.token", nonce: "raw-nonce", fullName: "Sam Lee")
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(retiredToken, "guest_tok")
        XCTAssertNil(pending.load())
        XCTAssertEqual(manager.state, .authenticated(userID: appleID, provider: .apple))
    }

    @MainActor
    func testSignInWithAppleLocalFallbackWorksWithoutRemoteClient() async {
        let store = InMemorySessionStore()
        let manager = AuthManager(client: nil, sessionStore: store)

        let ok = await manager.signInWithApple(payload: AppleSignInPayload(fullName: "Sam Lee"))
        XCTAssertTrue(ok)
        if case .authenticated(_, .localFallback) = manager.state {
            // Expected local fallback state.
        } else {
            XCTFail("Expected localFallback authenticated state, got \(manager.state)")
        }
    }

    @MainActor
    func testSignOutClearsSessionAndStore() async throws {
        let userID = UUID()
        let activeSession = SupabaseSession(
            accessToken: "tok",
            refreshToken: "ref",
            userID: userID,
            expiresAt: Date().addingTimeInterval(3600),
            isAnonymous: false,
            provider: "apple"
        )
        let (client, store) = try makeMockClient(initialSession: activeSession) { request in
            if request.url?.path == "/auth/v1/logout" {
                return (204, Data())
            }
            return (404, Data())
        }

        let manager = AuthManager(
            client: client,
            sessionStore: store,
            pendingGuestStore: InMemorySessionStore()
        )
        await manager.signOut()

        XCTAssertEqual(manager.state, .signedOut)
        XCTAssertNil(store.load())
        let clientSession = await client.currentSession()
        XCTAssertNil(clientSession)
    }

    // MARK: - Helpers

    /// URLSession often moves POST bodies onto `httpBodyStream` before URLProtocol sees them.
    private static func body(of request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }

    private func makeMockClient(
        initialSession: SupabaseSession? = nil,
        handler: @escaping (URLRequest) -> (Int, Data)
    ) throws -> (SupabaseHTTPClient, InMemorySessionStore) {
        let config = try XCTUnwrap(
            SupabaseConfiguration(urlString: "http://127.0.0.1:54421", anonKey: "sb_publishable_test")
        )
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [MockAuthURLProtocol.self]
        MockAuthURLProtocol.handler = handler
        let urlSession = URLSession(configuration: sessionConfig)
        let store = InMemorySessionStore(initialSession: initialSession)
        let client = SupabaseHTTPClient(
            configuration: config,
            urlSession: urlSession,
            initialSession: initialSession
        )
        return (client, store)
    }
}

private final class MockAuthURLProtocol: URLProtocol {
    static var handler: ((URLRequest) -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let (status, data) = handler(request)
        let response = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
