import Foundation

/// The only way a photo becomes a watch. There is no offline answer.
protocol WatchScanning: Sendable {
    func scan(jpeg: Data, dialText: [String], casebackJPEG: Data, casebackText: [String]) async throws -> ScanResponse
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

    func scan(jpeg: Data, dialText: [String], casebackJPEG: Data, casebackText: [String]) async throws -> ScanResponse {
        try await ensureSession()
        return try await client.identifyWatch(
            imageData: jpeg,
            dialText: dialText,
            casebackImageData: casebackJPEG,
            casebackText: casebackText
        )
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

    func scan(jpeg: Data, dialText: [String], casebackJPEG: Data, casebackText: [String]) async throws -> ScanResponse {
        throw ScanFailure.notConnected
    }

    func artwork(scanID: String, modelID: String?) async throws -> ScanArtwork {
        throw ScanFailure.notConnected
    }
    func price(_ ticket: PriceTicket) async throws -> PriceAnswer {
        throw ScanFailure.notConnected
    }
}

enum ScanPriceIssue: String, Sendable {
    case access, timedOut, unavailable

    var title: String {
        switch self {
        case .access: "Price access isn’t ready"
        case .timedOut: "This search needs more time"
        case .unavailable: "Couldn’t reach the price service"
        }
    }

    var message: String {
        switch self {
        case .access: "We couldn’t confirm your paid access. Restore your purchase in Settings, or continue with your watch’s details."
        case .timedOut: "You can try again in a moment, or add your watch without a price."
        case .unavailable: "Try again when you’re connected, or continue with your watch’s details."
        }
    }
}

enum ScanPriceLookup: Sendable {
    case answer(PriceAnswer)
    case issue(ScanPriceIssue)
}

/// Artwork can take longer; paid price searches have a separate wall-clock deadline.
struct ScanPolling: Sendable {
    /// Waits before each check, about 90 seconds in total.
    var waits: [Duration] = [.milliseconds(500)] + [2, 3, 5, 5, 5, 8, 8, 8, 10, 10, 12, 14].map { .seconds($0) }
    var priceTimeout: Duration = .seconds(25)

    /// `nil` when time runs out. The caller may ask again on a later launch.
    func result(scanID: String, modelID: String?, scanner: WatchScanning) async -> ScanArtwork? {
        await poll(refused: ScanArtwork.none) {
            let artwork = try await scanner.artwork(scanID: scanID, modelID: modelID)
            if case .pending = artwork { return nil }
            return artwork
        }
    }

    func price(_ ticket: PriceTicket, scanner: WatchScanning) async -> PriceAnswer? {
        switch await priceResult(ticket, scanner: scanner) {
        case .answer(let answer): answer
        case .issue(.unavailable): PriceAnswer(price: .none)
        case .issue: nil
        }
    }

    func priceResult(_ ticket: PriceTicket, scanner: WatchScanning) async -> ScanPriceLookup {
        await withTaskGroup(of: ScanPriceLookup.self) { group in
            group.addTask { await pollPrice(ticket, scanner: scanner) }
            group.addTask {
                try? await Task.sleep(for: priceTimeout)
                return .issue(.timedOut)
            }
            let first = await group.next() ?? .issue(.timedOut)
            group.cancelAll()
            return first
        }
    }

    private func pollPrice(_ ticket: PriceTicket, scanner: WatchScanning) async -> ScanPriceLookup {
        var accessRefusals = 0
        for wait in [.zero] + waits.map({ min($0, .seconds(2)) }) {
            do { if wait > .zero { try await Task.sleep(for: wait) } }
            catch { return .issue(.timedOut) }
            guard !Task.isCancelled else { return .issue(.timedOut) }
            do {
                let answer = try await scanner.price(ticket)
                if answer.price != .pending { return .answer(answer) }
            } catch let error as SupabaseBackendError where error.statusCode == 403 && error.code == "forbidden" {
                // Allow a newly verified purchase a short grace period, not a 90-second spinner.
                accessRefusals += 1
                if accessRefusals >= 4 { return .issue(.access) }
            } catch {
                if [.dailyLimit, .signedOut, .notConnected].contains(ScanFailure(error)) {
                    return .issue(.unavailable)
                }
            }
        }
        return .issue(accessRefusals > 0 ? .access : .timedOut)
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
