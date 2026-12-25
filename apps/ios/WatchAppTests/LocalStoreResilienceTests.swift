import XCTest
@testable import WatchApp

final class LocalStoreResilienceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppResilience-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testCorruptJSONRecoversToFreshDefaultState() throws {
        let storeURL = directory.appendingPathComponent("store.json")
        try Data("{ this is not valid json".utf8).write(to: storeURL)

        let service = LocalWatchAppService(directory: directory)
        let snapshot = service.loadSnapshot()

        XCTAssertTrue(snapshot.watches.isEmpty)
        XCTAssertTrue(snapshot.wishlist.isEmpty)
        XCTAssertEqual(snapshot.feedPosts.count, FeedSeed.posts().count)
        XCTAssertFalse(snapshot.inviteGate.isUnlocked)
        XCTAssertFalse(snapshot.onboarding.completed)
        XCTAssertEqual(snapshot.profile.displayName, "Collector")
        XCTAssertEqual(snapshot.entitlementState.plan, .free)
        XCTAssertEqual(snapshot.acceptedInviteCount, 0)

        service.flushPendingEvents()
        let recovered = try Data(contentsOf: storeURL)
        XCTAssertNoThrow(try JSONDecoder.iso8601.decode(LocalStore.self, from: recovered))
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: directory.appendingPathComponent("store.corrupt.json").path
            )
        )
    }

    func testTruncatedJSONRecoversWithoutCrashing() throws {
        let seed = LocalWatchAppService(directory: directory)
        _ = try seed.addWishlistItem(
            WishlistDraft(
                brand: "Grand Seiko",
                model: "Snowflake",
                reference: "SBGA211",
                estimatedPriceCents: 580_000,
                notes: "Keep me",
                artworkStyle: .generic,
                catalogID: SampleWatchCatalog.grandSeikoSnowflake.id
            )
        )
        let storeURL = directory.appendingPathComponent("store.json")
        seed.flushPendingEvents()
        let original = try Data(contentsOf: storeURL)
        try original.prefix(max(8, original.count / 3)).write(to: storeURL)

        let recovered = LocalWatchAppService(directory: directory)
        XCTAssertTrue(recovered.loadSnapshot().wishlist.isEmpty)
        XCTAssertFalse(recovered.loadSnapshot().onboarding.completed)
        recovered.flushPendingEvents()
        XCTAssertNoThrow(
            try JSONDecoder.iso8601.decode(
                LocalStore.self,
                from: Data(contentsOf: storeURL)
            )
        )
    }

    func testLegacyStoreStillDecodesWearLogs() throws {
        let seed = LocalWatchAppService(directory: directory)
        let saved = try seed.addWatch(
            WatchDraft(
                brand: "Omega",
                model: "Speedmaster Professional",
                reference: "310.30.42.50.01.001",
                costCents: 620_000,
                identificationStatus: .identified,
                identificationConfidence: 0.91,
                artworkStyle: .speedmaster,
                photoPath: nil,
                estimatedMarketValueCents: 640_000,
                historicalSeries: []
            )
        )
        _ = try seed.logWear(watchID: saved.id, on: Date(), note: nil)

        let storeURL = directory.appendingPathComponent("store.json")
        seed.flushPendingEvents()
        let decoded = try JSONDecoder.iso8601.decode(LocalStore.self, from: Data(contentsOf: storeURL))
        XCTAssertEqual(decoded.wearLogs.count, 1)
        XCTAssertEqual(decoded.wearLogs.first?.watchID, saved.id)

        let reloaded = LocalWatchAppService(directory: directory)
        XCTAssertEqual(reloaded.loadSnapshot().wearLogs.count, 1)
    }

    func testEmptyStoreFileRecoversToFreshDefaultState() throws {
        let storeURL = directory.appendingPathComponent("store.json")
        try Data().write(to: storeURL)

        let service = LocalWatchAppService(directory: directory)
        XCTAssertTrue(service.loadSnapshot().watches.isEmpty)
        XCTAssertEqual(service.loadSnapshot().profile.displayName, "Collector")
    }
}

private extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
