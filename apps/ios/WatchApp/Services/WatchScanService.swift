import Foundation

/// The only way a photo becomes a watch. There is no offline answer.
protocol WatchScanning: Sendable {
    func scan(jpeg: Data, dialText: [String]) async throws -> ScanResponse
    /// Reads the same photo again with every answer so far. The first call has none.
    /// `back` is a photo of the back. The server keeps no copy, so it goes along each time.
    func followUp(scanID: String, jpeg: Data, dialText: [String], answers: [ScanQuestionAnswer], back: Data?) async throws -> ScanResponse
    /// Starts a picture, or checks on one.
    func artwork(scanID: String, modelID: String?) async throws -> ScanArtwork
    /// Starts a price search, or checks on one. A search can take over a minute.
    func price(_ ticket: PriceTicket) async throws -> PriceAnswer
}

struct ScanFollowUp: Encodable, Sendable {
    var scanID: String
    var answers: [ScanQuestionAnswer]
    var backImageBase64: String?
    /// Tells the server this build takes typed answers and photos of the back.
    var canType = true

    enum CodingKeys: String, CodingKey {
        case scanID = "scan_id"
        case answers
        case backImageBase64 = "back_image_base64"
        case canType = "can_type"
    }
}

struct RemoteWatchScanner: WatchScanning {
    let client: SupabaseHTTPClient
    /// Restores or starts a session. Scans need one, and a first launch may have been offline.
    let ensureSession: @Sendable () async throws -> Void

    func scan(jpeg: Data, dialText: [String]) async throws -> ScanResponse {
        try await ensureSession()
        return try await client.identifyWatch(imageData: jpeg, dialText: dialText)
    }

    func followUp(scanID: String, jpeg: Data, dialText: [String], answers: [ScanQuestionAnswer], back: Data?) async throws -> ScanResponse {
        try await ensureSession()
        return try await client.identifyWatch(
            imageData: jpeg, dialText: dialText,
            followUp: ScanFollowUp(scanID: scanID, answers: answers, backImageBase64: back?.base64EncodedString())
        )
    }

    func artwork(scanID: String, modelID: String?) async throws -> ScanArtwork {
        try await ensureSession()
        return try await client.watchArtwork(scanID: scanID, modelID: modelID)
    }

    func price(_ ticket: PriceTicket) async throws -> PriceAnswer {
        try await ensureSession()
        return try await client.watchPrice(ticket)
    }
}

/// Used when the build has no server address. It fails, so nobody sees a made-up watch.
struct DisconnectedWatchScanner: WatchScanning {
    func followUp(scanID: String, jpeg: Data, dialText: [String], answers: [ScanQuestionAnswer], back: Data?) async throws -> ScanResponse {
        throw ScanFailure.notConnected
    }

    func scan(jpeg: Data, dialText: [String]) async throws -> ScanResponse {
        throw ScanFailure.notConnected
    }

    func artwork(scanID: String, modelID: String?) async throws -> ScanArtwork {
        throw ScanFailure.notConnected
    }
    func price(_ ticket: PriceTicket) async throws -> PriceAnswer {
        throw ScanFailure.notConnected
    }
}

/// How often to ask for a picture or a price that is not ready.
struct ScanPolling: Sendable {
    /// Waits before each check, about 90 seconds in total.
    var waits: [Duration] = [.milliseconds(500)] + [2, 3, 5, 5, 5, 8, 8, 8, 10, 10, 12, 14].map { .seconds($0) }

    /// `nil` when time runs out. The caller may ask again on a later launch.
    func result(scanID: String, modelID: String?, scanner: WatchScanning) async -> ScanArtwork? {
        await poll(refused: ScanArtwork.none) {
            let artwork = try await scanner.artwork(scanID: scanID, modelID: modelID)
            if case .pending = artwork { return nil }
            return artwork
        }
    }

    func price(_ ticket: PriceTicket, scanner: WatchScanning) async -> PriceAnswer? {
        await poll(refused: PriceAnswer(price: .none)) {
            let answer = try await scanner.price(ticket)
            return answer.price == .pending ? nil : answer
        }
    }

    private func poll<Answer>(refused: Answer, _ ask: () async throws -> Answer?) async -> Answer? {
        for wait in [.zero] + waits {
            if wait > .zero { try? await Task.sleep(for: wait) }
            if Task.isCancelled { return nil }
            do {
                if let answer = try await ask() { return answer }
            } catch {
                // One dropped request should not cost the answer. A limit or a lost session will not clear by itself.
                if [.dailyLimit, .signedOut, .notConnected].contains(ScanFailure(error)) { return refused }
            }
        }
        return nil
    }
}
