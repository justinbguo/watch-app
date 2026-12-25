import XCTest
@testable import WatchApp

final class CollectionWishlistServiceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppPhase2-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testEditAndDeleteWatch() throws {
        let service = LocalWatchAppService(directory: directory)
        let saved = try addSample(SampleWatchCatalog.rolexSubmariner, to: service)
        var edited = saved
        edited.model = "Submariner Date"
        edited.personalNotes = "Daily wearer"
        edited.hasBox = true
        edited.hasPapers = false
        edited.costCents = 990_000
        try service.updateWatch(edited)

        let afterEdit = service.loadSnapshot()
        XCTAssertEqual(afterEdit.watches.first?.model, "Submariner Date")
        XCTAssertEqual(afterEdit.watches.first?.personalNotes, "Daily wearer")
        XCTAssertEqual(afterEdit.watches.first?.hasPapers, false)
        XCTAssertEqual(afterEdit.watches.first?.costCents, 990_000)
        XCTAssertTrue(afterEdit.events.contains(where: { $0.name == "watch_updated" }))

        try service.deleteWatch(id: saved.id)
        let afterDelete = service.loadSnapshot()
        XCTAssertTrue(afterDelete.watches.isEmpty)
        XCTAssertTrue(afterDelete.valuations.isEmpty)
        XCTAssertTrue(afterDelete.events.contains(where: { $0.name == "watch_deleted" }))
    }

    func testWearLoggingPersistsAndDedupesSameDay() throws {
        let service = LocalWatchAppService(directory: directory)
        let saved = try addSample(SampleWatchCatalog.omegaSpeedmaster, to: service)
        let first = try service.logWear(watchID: saved.id, on: Date(), note: "  Dinner out ")
        XCTAssertEqual(first.note, "Dinner out")
        let second = try service.logWear(watchID: saved.id, on: Date(), note: "Dinner, then a show")
        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(service.loadSnapshot().wearLogs.count, 1)

        let reloaded = LocalWatchAppService(directory: directory)
        XCTAssertEqual(reloaded.loadSnapshot().wearLogs.count, 1)
        XCTAssertEqual(reloaded.loadSnapshot().wearLogs.first?.watchID, saved.id)
        XCTAssertEqual(reloaded.loadSnapshot().wearLogs.first?.note, "Dinner, then a show")

        try service.deleteWatch(id: saved.id)
        XCTAssertTrue(service.loadSnapshot().wearLogs.isEmpty)
    }

    func testWearsCountOncePerDayPerWatch() throws {
        let service = LocalWatchAppService(directory: directory)
        let omega = try addSample(SampleWatchCatalog.omegaSpeedmaster, to: service)
        let rolex = try addSample(SampleWatchCatalog.rolexSubmariner, to: service)
        let today = Date()
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: today))
        _ = try service.logWear(watchID: omega.id, on: yesterday, note: nil)
        _ = try service.logWear(watchID: omega.id, on: today, note: nil)
        _ = try service.logWear(watchID: rolex.id, on: today, note: "   ")

        let logs = service.loadSnapshot().wearLogs
        XCTAssertEqual(logs.filter { $0.watchID == omega.id }.count, 2)
        XCTAssertEqual(logs.filter { $0.watchID == rolex.id }.count, 1)
        XCTAssertNil(logs.first { $0.watchID == rolex.id }?.note)
    }

    @MainActor
    func testLogWearPostsToFeedOnlyWhenOptedIn() throws {
        let service = LocalWatchAppService(directory: directory)
        let watch = try addSample(SampleWatchCatalog.omegaSpeedmaster, to: service)
        service.setTesterFeedProgress(3)
        let state = AppState(service: service)
        let before = state.feedPosts.count

        try state.logWearToday(watch: watch, note: "Rainy commute", postsToFeed: false)
        XCTAssertEqual(state.feedPosts.count, before)
        XCTAssertEqual(state.wearToday(for: watch.id)?.note, "Rainy commute")

        try state.logWearToday(watch: watch, note: "", postsToFeed: true)
        let post = try XCTUnwrap(state.feedPosts.first { $0.watchID == watch.id })
        XCTAssertEqual(state.feedPosts.count, before + 1)
        XCTAssertEqual(post.description, FeedPostDraft.wearFallbackCaption)
        XCTAssertNil(post.ratingLabel)
        XCTAssertEqual(state.wearLogs(for: watch.id).count, 1)
        XCTAssertEqual(state.lastWear?.watch.id, watch.id)
    }

    @MainActor
    func testLogWearPostsWhileFeedStaysLockedUntilThreeInvites() throws {
        let service = LocalWatchAppService(directory: directory)
        let watch = try addSample(SampleWatchCatalog.omegaSpeedmaster, to: service)
        let state = AppState(service: service)
        try state.logWearToday(watch: watch, note: "First wear", postsToFeed: true)
        XCTAssertEqual(state.wearLogs(for: watch.id).count, 1)
        XCTAssertFalse(state.isFeedUnlocked, "Posting a wear does not unlock the Feed")
        XCTAssertTrue(
            FeedPreviewGate.previewPosts(state.feedPosts, unlocked: false).contains { $0.description == "First wear" },
            "A locked Feed still shows the collector's own post"
        )
    }

    @MainActor
    func testWearPostCarriesPhotoAndUpdatesInPlace() throws {
        let service = LocalWatchAppService(directory: directory)
        let watch = try addSample(SampleWatchCatalog.omegaSpeedmaster, to: service)
        let state = AppState(service: service)
        let photo = Data("wrist shot".utf8)
        let before = state.feedPosts.count

        try state.logWearToday(watch: watch, note: "Dinner", photoData: photo, postsToFeed: true)
        let post = try XCTUnwrap(state.feedPosts.first)
        XCTAssertEqual(post.description, "Dinner")
        XCTAssertEqual(post.photoPath.flatMap { state.photoData(for: $0) }, photo)
        XCTAssertTrue(state.isPostedToFeed(state.wearToday(for: watch.id)))

        try state.logWearToday(watch: watch, note: "Dinner, then a show", postsToFeed: true)
        let reloaded = AppState(service: LocalWatchAppService(directory: directory))
        XCTAssertEqual(reloaded.feedPosts.count, before + 1, "An edit must not post twice")
        let updated = try XCTUnwrap(reloaded.feedPosts.first { $0.id == post.id })
        XCTAssertEqual(updated.description, "Dinner, then a show")
        XCTAssertEqual(updated.photoPath.flatMap { reloaded.photoData(for: $0) }, photo, "An edit keeps the photo")
    }

    func testWishlistReorderPersistsRank() throws {
        let service = LocalWatchAppService(directory: directory)
        let first = try service.addWishlistItem(draft(for: SampleWatchCatalog.rolexSubmariner))
        let second = try service.addWishlistItem(draft(for: SampleWatchCatalog.omegaSpeedmaster))
        let third = try service.addWishlistItem(draft(for: SampleWatchCatalog.tudorBlackBay58))
        XCTAssertEqual(service.loadSnapshot().wishlist.map(\.id), [first.id, second.id, third.id])

        try service.reorderWishlist(ids: [third.id, first.id, second.id])
        let ranked = service.loadSnapshot().wishlist
        XCTAssertEqual(ranked.map(\.id), [third.id, first.id, second.id])
        XCTAssertEqual(ranked.map(\.rank), [0, 1, 2])

        let reloaded = LocalWatchAppService(directory: directory)
        XCTAssertEqual(reloaded.loadSnapshot().wishlist.map(\.id), [third.id, first.id, second.id])
        XCTAssertTrue(service.loadSnapshot().events.contains(where: { $0.name == "wishlist_reordered" }))
    }

    func testMoveWishlistItemToCollectionIsAtomicAndHonorsCap() throws {
        let service = LocalWatchAppService(directory: directory)
        try addSampleWatches(count: 3, to: service)
        let item = try service.addWishlistItem(draft(for: SampleWatchCatalog.cartierSantos))

        XCTAssertThrowsError(
            try service.moveWishlistItemToCollection(
                id: item.id,
                confirmation: MoveToCollectionDraft(
                    costCents: 700_000,
                    hasBox: true,
                    hasPapers: true,
                    monthBought: Date(),
                    personalNotes: "Bought at the boutique"
                )
            )
        ) { error in
            XCTAssertEqual(error as? LocalStoreError, .watchLimitReached)
        }
        XCTAssertEqual(service.loadSnapshot().wishlist.count, 1)
        XCTAssertEqual(service.loadSnapshot().watches.count, 3)

        service.startTrial(plan: .standardAnnual, offer: .listPrice)
        let moved = try service.moveWishlistItemToCollection(
            id: item.id,
            confirmation: MoveToCollectionDraft(
                costCents: 700_000,
                hasBox: true,
                hasPapers: false,
                monthBought: Date(),
                personalNotes: "Bought at the boutique"
            )
        )
        let snapshot = service.loadSnapshot()
        XCTAssertEqual(moved.brand, "Cartier")
        XCTAssertEqual(moved.costCents, 700_000)
        XCTAssertEqual(moved.hasBox, true)
        XCTAssertEqual(moved.hasPapers, false)
        XCTAssertEqual(snapshot.watches.count, 4)
        XCTAssertTrue(snapshot.wishlist.isEmpty)
        XCTAssertTrue(snapshot.events.contains(where: { $0.name == "wishlist_moved_to_collection" }))
    }

    func testDemoCollectionDoesNotConsumeFreeCapAndReplacesOnFirstOwnedWatch() throws {
        let service = LocalWatchAppService(directory: directory)
        service.seedDemoCollection()
        let seeded = service.loadSnapshot()
        XCTAssertEqual(seeded.watches.count, 3)
        XCTAssertTrue(seeded.onboarding.usedDemoCollection)
        XCTAssertTrue(
            SampleWatchCatalog.isDemoCollection(
                usedDemoCollection: seeded.onboarding.usedDemoCollection,
                watches: seeded.watches
            )
        )
        XCTAssertEqual(
            SampleWatchCatalog.ownedWatchCount(
                usedDemoCollection: seeded.onboarding.usedDemoCollection,
                watches: seeded.watches
            ),
            0
        )
        XCTAssertTrue(seeded.entitlementState.canAddWatch(currentCount: 0))

        let owned = try addSample(SampleWatchCatalog.cartierSantos, to: service)
        let afterAdd = service.loadSnapshot()
        XCTAssertEqual(afterAdd.watches.map(\.id), [owned.id])
        XCTAssertEqual(afterAdd.watches.first?.brand, "Cartier")
        XCTAssertFalse(afterAdd.onboarding.usedDemoCollection)
        XCTAssertFalse(
            SampleWatchCatalog.isDemoCollection(
                usedDemoCollection: afterAdd.onboarding.usedDemoCollection,
                watches: afterAdd.watches
            )
        )

        try addSample(SampleWatchCatalog.seikoSKX, to: service)
        try addSample(SampleWatchCatalog.grandSeikoSnowflake, to: service)
        XCTAssertEqual(service.loadSnapshot().watches.count, 3)
        XCTAssertThrowsError(try addSample(SampleWatchCatalog.casioGShock, to: service))
        XCTAssertEqual(service.loadSnapshot().watches.count, 3)
    }

    func testMoveKeepsMarketValueWhenTheTargetIsLower() throws {
        let service = LocalWatchAppService(directory: directory)
        let sample = SampleWatchCatalog.grandSeikoSnowflake
        let item = try service.addWishlistItem(WishlistWatch(sample: sample).draft(targetCents: 400_000, notes: nil))
        let moved = try service.moveWishlistItemToCollection(
            id: item.id,
            confirmation: MoveToCollectionDraft(
                costCents: 410_000,
                hasBox: true,
                hasPapers: true,
                monthBought: Date(),
                personalNotes: nil
            )
        )
        let latest = service.loadSnapshot().valuations
            .filter { $0.watchID == moved.id }
            .max { $0.valuedAt < $1.valuedAt }
        XCTAssertEqual(latest?.estimatedValueCents, sample.estimatedMarketValueCents)
        XCTAssertEqual(moved.costCents, 410_000)
    }

    func testDemoCollectionAllowsWishlistMoveAndKeepsOwnedCap() throws {
        let service = LocalWatchAppService(directory: directory)
        service.seedDemoCollection()
        let item = try service.addWishlistItem(draft(for: SampleWatchCatalog.grandSeikoSnowflake))
        let moved = try service.moveWishlistItemToCollection(
            id: item.id,
            confirmation: MoveToCollectionDraft(
                costCents: 580_000,
                hasBox: true,
                hasPapers: true,
                monthBought: Date(),
                personalNotes: "First owned piece"
            )
        )
        let snapshot = service.loadSnapshot()
        XCTAssertEqual(moved.brand, "Grand Seiko")
        XCTAssertEqual(snapshot.watches.count, 1)
        XCTAssertEqual(snapshot.watches.first?.brand, "Grand Seiko")
        XCTAssertFalse(snapshot.onboarding.usedDemoCollection)
        XCTAssertTrue(snapshot.wishlist.isEmpty)
    }

    func testWishlistEditAndDelete() throws {
        let service = LocalWatchAppService(directory: directory)
        var item = try service.addWishlistItem(draft(for: SampleWatchCatalog.seikoSKX))
        item.notes = "Wait for a price drop"
        item.estimatedPriceCents = 25_000
        try service.updateWishlistItem(item)
        XCTAssertEqual(service.loadSnapshot().wishlist.first?.notes, "Wait for a price drop")
        XCTAssertEqual(service.loadSnapshot().wishlist.first?.estimatedPriceCents, 25_000)

        try service.deleteWishlistItem(id: item.id)
        XCTAssertTrue(service.loadSnapshot().wishlist.isEmpty)
    }

    private func draft(for reference: SampleWatchReference) -> WishlistDraft {
        WishlistDraft(
            brand: reference.brand,
            model: reference.model,
            reference: reference.referenceNumber,
            estimatedPriceCents: reference.estimatedMarketValueCents,
            notes: "Target",
            artworkStyle: reference.artworkStyle,
            catalogID: reference.id
        )
    }

    @discardableResult
    private func addSample(_ reference: SampleWatchReference, to service: LocalWatchAppService) throws -> Watch {
        let result = reference.identification(confidence: reference.sampleConfidence)
        return try service.addWatch(
            WatchDraft(
                brand: result.brand,
                model: result.model,
                reference: result.referenceNumber,
                costCents: 100_000,
                identificationStatus: .identified,
                identificationConfidence: result.confidence,
                artworkStyle: result.artworkStyle,
                photoPath: nil,
                estimatedMarketValueCents: result.estimatedMarketValueCents,
                historicalSeries: result.historicalSeries
            )
        )
    }

    private func addSampleWatches(count: Int, to service: LocalWatchAppService) throws {
        for index in 0..<count {
            let reference = SampleWatchCatalog.all[index % SampleWatchCatalog.all.count]
            _ = try addSample(reference, to: service)
        }
    }
}
