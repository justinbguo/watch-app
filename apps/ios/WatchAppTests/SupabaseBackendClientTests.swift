import XCTest
@testable import WatchApp

final class SupabaseBackendClientTests: XCTestCase {
    // MARK: - MoneyConverter

    func testMoneyConverterExactDecimalRoundTrip() {
        XCTAssertEqual(MoneyConverter.centsToDollarString(0), "0.00")
        XCTAssertEqual(MoneyConverter.centsToDollarString(1), "0.01")
        XCTAssertEqual(MoneyConverter.centsToDollarString(11_988), "119.88")
        XCTAssertEqual(MoneyConverter.centsToDollarString(1_085_000), "10850.00")
        XCTAssertEqual(MoneyConverter.centsToDollarString(-40_005), "-400.05")

        XCTAssertEqual(MoneyConverter.dollarsToCents(Decimal(string: "119.88")!), 11_988)
        XCTAssertEqual(MoneyConverter.dollarsToCents(Decimal(string: "19.99")!), 1_999)
        XCTAssertEqual(MoneyConverter.dollarsToCents(Decimal(string: "10850.00")!), 1_085_000)
        XCTAssertEqual(MoneyConverter.dollarStringToCents("77.88"), 7_788)
        XCTAssertEqual(MoneyConverter.dollarStringToCents("  -12.50 "), -1_250)
        XCTAssertNil(MoneyConverter.dollarStringToCents("not-a-number"))
    }

    // MARK: - SupabaseConfiguration

    func testUnitTestsDoNotInheritTheLocalBackendConnection() {
        XCTAssertNil(SupabaseConfiguration.current())
    }

    func testConfigurationRejectsServiceRoleKeysAndAcceptsAnonKey() {
        let anonPayload = Data(#"{"role":"anon","iss":"supabase"}"#.utf8).base64EncodedString()
        let servicePayload = Data(#"{"role":"service_role","iss":"supabase"}"#.utf8).base64EncodedString()
        let header = Data(#"{"alg":"HS256","typ":"JWT"}"#.utf8).base64EncodedString()

        let anonJWT = "\(header).\(anonPayload).sig"
        let serviceJWT = "\(header).\(servicePayload).sig"

        XCTAssertNotNil(SupabaseConfiguration(urlString: "https://example.supabase.co", anonKey: anonJWT))
        XCTAssertNil(SupabaseConfiguration(urlString: "https://example.supabase.co", anonKey: serviceJWT))
        XCTAssertNil(SupabaseConfiguration(urlString: "https://example.supabase.co", anonKey: "sb_secret_12345"))
        XCTAssertNil(SupabaseConfiguration(urlString: "ftp://example.supabase.co", anonKey: anonJWT))
        XCTAssertNil(SupabaseConfiguration(urlString: "", anonKey: anonJWT))
    }

    // MARK: - SupabaseHTTPClient

    func testHTTPClientCallsHealthAuthEntitlementsAndParsesStructuredErrors() async throws {
        let config = try XCTUnwrap(
            SupabaseConfiguration(urlString: "http://127.0.0.1:54421", anonKey: "sb_publishable_test")
        )
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [MockSupabaseURLProtocol.self]
        let mockSession = URLSession(configuration: sessionConfig)

        let userID = UUID()
        MockSupabaseURLProtocol.handler = { request in
            let path = request.url?.path ?? ""
            switch path {
            case "/functions/v1/health":
                return (200, Data(#"{"status":"ok","catalog_count":42}"#.utf8))
            case "/auth/v1/signup":
                let json = """
                {"access_token":"tok_123","refresh_token":"ref_123","expires_at":1900000000,"user":{"id":"\(userID.uuidString)"}}
                """
                return (200, Data(json.utf8))
            case "/functions/v1/me-entitlements":
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer tok_123")
                XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
                let json = """
                {"user_id":"\(userID.uuidString)","tier":"free","plan":"free","offer":"list_price","status":"active","product_id":null,"expires_at":null,"trial_ends_at":null,"source":"system","watch_limit":10,"owned_watch_count":1,"can_add_watch":true,"accepted_invite_count":0,"feed_unlocked":false,"ai_scans_used_24h":0,"ai_scans_limit_24h":5,"ai_scans_remaining_24h":5}
                """
                return (200, Data(json.utf8))
            case "/functions/v1/create-upload-url":
                let payload = try JSONSerialization.jsonObject(with: MockSupabaseURLProtocol.body(from: request)) as? [String: Any]
                XCTAssertEqual(payload?["bucket"] as? String, "feed-photos")
                XCTAssertEqual(payload?["content_type"] as? String, "image/jpeg")
                let json = """
                {"bucket":"feed-photos","path":"\(userID.uuidString.lowercased())/shot.jpg","signed_url":"http://127.0.0.1:54421/storage/v1/object/upload/sign/feed-photos/shot.jpg?token=abc","token":"abc","content_type":"image/jpeg"}
                """
                return (200, Data(json.utf8))
            case "/functions/v1/identify-watch":
                let json = """
                {"error":{"code":"rate_limited","message":"Daily limit reached.","request_id":"req_429"}}
                """
                return (429, Data(json.utf8))
            default:
                return (404, Data(#"{"error":{"code":"not_found","message":"Not found"}}"#.utf8))
            }
        }

        let client = SupabaseHTTPClient(configuration: config, urlSession: mockSession)
        let catalogCount = try await client.health()
        XCTAssertEqual(catalogCount, 42)

        let session = try await client.signInAnonymously()
        XCTAssertEqual(session.userID, userID)

        let summary = try await client.fetchEntitlementSummary()
        XCTAssertEqual(summary.tier, "free")
        XCTAssertEqual(summary.watchLimit, 10)
        XCTAssertEqual(summary.aiScansRemaining24h, 5)

        let grant = try await client.createUploadURL(bucket: "feed-photos", contentType: "image/jpeg", byteSize: 2048)
        XCTAssertEqual(grant.bucket, "feed-photos")
        XCTAssertTrue(grant.path.hasSuffix("shot.jpg"))

        do {
            _ = try await client.identifyWatch(imageData: Data([0xff, 0xd8, 0xff]))
            XCTFail("Expected 429 rate_limited error")
        } catch let error as SupabaseBackendError {
            XCTAssertEqual(error.statusCode, 429)
            XCTAssertEqual(error.code, "rate_limited")
            XCTAssertEqual(error.requestID, "req_429")
        }
    }
}

private final class MockSupabaseURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    /// URLSession often moves POST bodies onto `httpBodyStream` before a protocol sees them.
    static func body(from request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 1_024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }

    override func startLoading() {
        guard let handler = Self.handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (status, data) = try handler(request)
            let response = HTTPURLResponse(
                url: url,
                statusCode: status,
                httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]
            )!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
