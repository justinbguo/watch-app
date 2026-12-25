import XCTest
@testable import WatchApp

final class LocalWatchAppServiceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testPersistsWatchesAcrossServiceReinit() throws {
        let first = LocalWatchAppService(directory: directory)
        let result = SampleWatchCatalog.rolexSubmariner.identification(confidence: 0.96)
        let draft = WatchDraft(
            brand: result.brand,
            model: result.model,
            reference: result.referenceNumber,
            costCents: 980_000,
            identificationStatus: .identified,
            identificationConfidence: result.confidence,
            artworkStyle: result.artworkStyle,
            photoPath: nil,
            estimatedMarketValueCents: result.estimatedMarketValueCents,
            historicalSeries: result.historicalSeries
        )
        let saved = try first.addWatch(draft)
        XCTAssertEqual(first.loadSnapshot().watches.count, 1)
        first.flushPendingEvents()

        let second = LocalWatchAppService(directory: directory)
        let snapshot = second.loadSnapshot()
        XCTAssertEqual(snapshot.watches.count, 1)
        XCTAssertEqual(snapshot.watches.first?.id, saved.id)
        XCTAssertEqual(snapshot.watches.first?.reference, "124060")
        XCTAssertEqual(snapshot.watches.first?.costCents, 980_000)
        XCTAssertFalse(snapshot.valuations.isEmpty)
        XCTAssertTrue(snapshot.events.contains(where: { $0.name == "watch_added" }))
    }

    func testEventBurstSharesOneWriteAndSurvivesResigningActive() throws {
        let service = LocalWatchAppService(directory: directory)
        let storeURL = directory.appendingPathComponent("store.json")
        service.flushPendingEvents()
        let before = try Data(contentsOf: storeURL)
        for index in 0..<5 {
            service.track(AnalyticsEvent(name: "burst_\(index)"))
        }
        XCTAssertEqual(try Data(contentsOf: storeURL), before)
        XCTAssertEqual(service.loadSnapshot().events.suffix(5).map(\.name), (0..<5).map { "burst_\($0)" })

        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        let reloaded = LocalWatchAppService(directory: directory).loadSnapshot()
        XCTAssertEqual(reloaded.events.suffix(5).map(\.name), (0..<5).map { "burst_\($0)" })
    }

    func testSavedPhotoIsServedUntilTheAccountIsDeleted() throws {
        let service = LocalWatchAppService(directory: directory)
        let photo = Data("photo".utf8)
        let path = try service.savePhoto(photo, watchID: UUID())
        XCTAssertEqual(service.photoData(path: path), photo)
        XCTAssertEqual(LocalWatchAppService(directory: directory).photoData(path: path), photo, "The photo must be on disk")

        service.deleteAccount()
        XCTAssertNil(service.photoData(path: path), "A cached photo must not outlive the account")
    }

    func testPlaceholderIdentificationMatchesSampleAndAllowsManualOverride() {
        let identified = PlaceholderWatchIdentifier.identify(
            sampleID: SampleWatchCatalog.omegaSpeedmaster.id,
            photoData: nil
        )
        XCTAssertEqual(identified.brand, "Omega")
        XCTAssertEqual(identified.referenceNumber, "310.30.42.50.01.001")
        XCTAssertEqual(identified.estimatedMarketValueCents, 640_000)
        XCTAssertGreaterThan(identified.confidence, 0.9)
        XCTAssertEqual(identified.historicalSeries.count, 13)

        let overridden = identified.applyingManualOverride(
            brand: "Omega",
            model: "Speedmaster",
            referenceNumber: "311.30.42.30.01.005",
            estimatedMarketValueCents: 610_000
        )
        XCTAssertEqual(overridden.model, "Speedmaster")
        XCTAssertEqual(overridden.referenceNumber, "311.30.42.30.01.005")
        XCTAssertEqual(overridden.estimatedMarketValueCents, 610_000)
        XCTAssertLessThan(overridden.confidence, identified.confidence)
    }

    func testPhotoIdentificationIsDeterministic() {
        let photo = Data("same-watch-photo".utf8)
        let first = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: photo)
        let second = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: photo)
        XCTAssertEqual(first.catalogID, second.catalogID)
        XCTAssertFalse(first.brand.isEmpty)
    }

    func testEntitlementTierCaps() throws {
        let service = LocalWatchAppService(directory: directory)
        try addSampleWatches(count: 3, to: service)
        XCTAssertFalse(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 3))
        XCTAssertThrowsError(try addSampleWatches(count: 1, to: service))

        service.startTrial(plan: .standardMonthly, offer: .listPrice)
        XCTAssertTrue(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 3))
        service.startTrial(plan: .standardAnnual, offer: .listPrice)
        XCTAssertTrue(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 3))
        try addSampleWatches(count: 7, to: service)
        XCTAssertEqual(service.loadSnapshot().watches.count, 10)
        XCTAssertThrowsError(try addSampleWatches(count: 1, to: service))

        service.startTrial(plan: .premiumAnnual, offer: .listPrice)
        try addSampleWatches(count: 2, to: service)
        XCTAssertEqual(service.loadSnapshot().watches.count, 12)
        XCTAssertNil(service.loadSnapshot().entitlementState.watchLimit)
    }

    func testInviteRedemptionIsIdempotent() {
        let service = LocalWatchAppService(directory: directory)
        let friend = UUID()
        let first = service.redeemInvite(inviteeID: friend)
        XCTAssertEqual(first.acceptedCount, 1)
        let second = service.redeemInvite(inviteeID: friend)
        XCTAssertEqual(second.acceptedCount, 1)

        _ = service.redeemInvite(inviteeID: UUID())
        let unlocked = service.redeemInvite(inviteeID: UUID())
        XCTAssertEqual(unlocked.acceptedCount, 3)
        XCTAssertTrue(unlocked.isUnlocked)
        XCTAssertNotNil(service.loadSnapshot().profile.feedUnlockedAt)
    }

    func testRestorePurchasesReturnsLastPlan() {
        let service = LocalWatchAppService(directory: directory)
        service.startTrial(plan: .standardAnnual, offer: .listPrice)
        service.continueFree()
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)
        let restored = service.restorePurchases()
        XCTAssertEqual(restored.plan, .standardAnnual)
        XCTAssertEqual(restored.offer, .listPrice)
    }

    func testRescueOfferPersistsAndRestores() {
        let service = LocalWatchAppService(directory: directory)
        service.startTrial(plan: .standardAnnual, offer: .rescue)
        var snapshot = service.loadSnapshot()
        XCTAssertEqual(snapshot.entitlementState.plan, .standardAnnual)
        XCTAssertEqual(snapshot.entitlementState.offer, .rescue)
        XCTAssertTrue(snapshot.entitlementState.isRescueOffer)
        XCTAssertEqual(snapshot.entitlement.productID, "watchapp.standard.annual.rescue")
        XCTAssertTrue(snapshot.entitlementState.membershipCopy.contains("$6.49/mo"))
        XCTAssertTrue(snapshot.events.contains(where: { $0.name == "rescue_offer_claimed" }))

        service.continueFree()
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)
        XCTAssertEqual(service.loadSnapshot().entitlementState.offer, .listPrice)

        let restored = service.restorePurchases()
        XCTAssertEqual(restored.plan, .standardAnnual)
        XCTAssertEqual(restored.offer, .rescue)

        service.setTesterPlan(.premiumAnnual, offer: .rescue)
        snapshot = service.loadSnapshot()
        XCTAssertEqual(snapshot.entitlementState.plan, .premiumAnnual)
        XCTAssertEqual(snapshot.entitlementState.offer, .rescue)
        XCTAssertTrue(snapshot.entitlementState.membershipCopy.contains("$19.50/mo"))
        XCTAssertNil(snapshot.entitlementState.watchLimit)
    }

    @discardableResult
    private func addSampleWatches(count: Int, to service: LocalWatchAppService) throws -> [Watch] {
        try (0..<count).map { index in
            let reference = SampleWatchCatalog.all[index % SampleWatchCatalog.all.count]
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
    }
}
