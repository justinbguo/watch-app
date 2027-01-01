import XCTest
@testable import WatchApp

@MainActor
final class PurchaseCoordinatorTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("watchapp-purchases-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testPricingCatalogMapsStoreProductIDs() {
        XCTAssertEqual(
            PricingCatalog.storeProductIDs,
            [
                "watchapp.standard.monthly",
                "watchapp.standard.annual",
                "watchapp.standard.annual.rescue",
                "watchapp.standard.lifetime"
            ]
        )
        XCTAssertEqual(PricingCatalog.planAndOffer(forProductID: "watchapp.standard.annual")?.0, .standardAnnual)
        XCTAssertEqual(PricingCatalog.planAndOffer(forProductID: "watchapp.standard.annual.rescue")?.1, .rescue)
        XCTAssertEqual(PricingCatalog.planAndOffer(forProductID: "watchapp.standard.lifetime")?.0, .lifetime)
        XCTAssertEqual(PricingCatalog.annual.rescue.billedCents, 2_499)
        XCTAssertEqual(PricingCatalog.annual.rescue.monthlyCents, 208)
        XCTAssertNil(PricingCatalog.planAndOffer(forProductID: "unknown.product"))
    }

    func testStubPurchaseStartsAnnualTrialAndUnlocksTheFreeCap() async throws {
        let service = LocalWatchAppService(directory: directory)
        try addWatches(count: 10, to: service)
        XCTAssertFalse(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 10))

        let stub = StubPurchaseService()
        let coordinator = makeCoordinator(service: service, purchases: stub)
        let result = await coordinator.purchase(plan: .standardAnnual, offer: .listPrice)
        XCTAssertEqual(result, .entitled)
        XCTAssertEqual(stub.purchasedProductIDs, ["watchapp.standard.annual"])

        let state = service.loadSnapshot().entitlementState
        XCTAssertEqual(state.plan, .standardAnnual)
        XCTAssertEqual(state.status, .trialing)
        XCTAssertTrue(state.canAddWatch(currentCount: 10))
        try addWatches(count: 1, to: service)
        XCTAssertEqual(service.loadSnapshot().watches.count, 11)
    }

    func testRescuePurchaseUsesTheDiscountedAnnualProduct() async throws {
        let service = LocalWatchAppService(directory: directory)
        let stub = StubPurchaseService()
        let coordinator = makeCoordinator(service: service, purchases: stub)
        let result = await coordinator.purchase(plan: .standardAnnual, offer: .rescue)
        XCTAssertEqual(result, .entitled)
        XCTAssertEqual(stub.purchasedProductIDs, ["watchapp.standard.annual.rescue"])
        XCTAssertEqual(service.loadSnapshot().entitlementState.offer, .rescue)
        XCTAssertTrue(service.loadSnapshot().entitlementState.isRescueOffer)
    }

    func testCancelledPurchaseLeavesTheFreePlanInPlace() async {
        let service = LocalWatchAppService(directory: directory)
        let stub = StubPurchaseService()
        stub.purchaseResult = .cancelled
        let coordinator = makeCoordinator(service: service, purchases: stub)
        let result = await coordinator.purchase(plan: .standardMonthly, offer: .listPrice)
        XCTAssertEqual(result, .cancelled)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)
    }

    func testUnavailableProductsSurfaceAnError() async {
        let service = LocalWatchAppService(directory: directory)
        let stub = StubPurchaseService()
        stub.productsAvailable = false
        let coordinator = makeCoordinator(service: service, purchases: stub)
        let result = await coordinator.purchase(plan: .standardAnnual, offer: .listPrice)
        guard case .failed(let message) = result else {
            return XCTFail("Expected a purchase failure")
        }
        XCTAssertTrue(message.contains("App Store"))
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)
    }

    func testRestoreAppliesTheLastStoreKitPurchase() async throws {
        let service = LocalWatchAppService(directory: directory)
        let stub = StubPurchaseService()
        stub.seed([
            VerifiedPurchase(
                productID: "watchapp.standard.monthly",
                isTrial: false,
                expirationDate: Date().addingTimeInterval(86_400),
                originalTransactionID: "tx-restore"
            )
        ])
        let coordinator = makeCoordinator(service: service, purchases: stub)
        let result = await coordinator.restore()
        XCTAssertEqual(result, .entitled)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .standardMonthly)
        XCTAssertEqual(service.loadSnapshot().entitlementState.status, .active)
        XCTAssertTrue(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 8))
    }

    func testRestoreAppliesLifetimeWithoutAnExpiration() async throws {
        let service = LocalWatchAppService(directory: directory)
        let stub = StubPurchaseService()
        stub.seed([
            VerifiedPurchase(
                productID: "watchapp.standard.lifetime",
                isTrial: false,
                expirationDate: nil,
                originalTransactionID: "tx-lifetime"
            )
        ])
        let coordinator = makeCoordinator(service: service, purchases: stub)
        let result = await coordinator.restore()
        XCTAssertEqual(result, .entitled)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .lifetime)
        XCTAssertEqual(service.loadSnapshot().entitlementState.status, .active)
        XCTAssertNil(service.loadSnapshot().entitlementState.expiresAt)
        XCTAssertTrue(service.loadSnapshot().entitlementState.grantsPaidAccess)
        XCTAssertTrue(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 20))
    }

    func testRestoreWithoutPurchasesFails() async {
        let service = LocalWatchAppService(directory: directory)
        let coordinator = makeCoordinator(service: service, purchases: StubPurchaseService())
        let result = await coordinator.restore()
        guard case .failed = result else {
            return XCTFail("Expected restore to fail with no purchases")
        }
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)
    }

    func testServerEntitlementRefreshAppliesPaidPlanAndFallsBackWhenOffline() async {
        let service = LocalWatchAppService(directory: directory)
        let remote = FakeEntitlementRemote()
        remote.summary = RemoteEntitlementSummary(
            userID: UUID(),
            tier: "standard",
            plan: "standard_annual",
            offer: "rescue",
            status: "trialing",
            productID: "watchapp.standard.annual.rescue",
            expiresAt: Date().addingTimeInterval(86_400),
            trialEndsAt: Date().addingTimeInterval(86_400),
            source: "superwall",
            watchLimit: nil,
            watchCount: 3,
            canAddWatch: true,
            aiScansUsed24h: 0,
            aiScansLimit24h: 50,
            aiScansRemaining24h: 50,
            feedUnlocked: false,
            acceptedInvites: 0
        )
        let sync = EntitlementSync(
            remote: remote,
            purchases: StubPurchaseService(),
            current: { service.loadSnapshot().entitlementState },
            apply: { service.applyEntitlementState($0) }
        )

        let refreshed = await sync.refresh()
        XCTAssertEqual(refreshed, .refreshed)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .standardAnnual)
        XCTAssertEqual(service.loadSnapshot().entitlementState.offer, .rescue)
        XCTAssertTrue(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 10))

        remote.error = URLError(.notConnectedToInternet)
        service.applyEntitlementState(.free())
        let offline = await sync.refresh()
        XCTAssertEqual(offline, .offline)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)

        service.applyEntitlementState(
            EntitlementMapping.state(
                from: remote.summary!,
                preserving: .free()
            )
        )
        let stillCached = await sync.refresh()
        XCTAssertEqual(stillCached, .offline)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .standardAnnual)
        XCTAssertTrue(service.loadSnapshot().entitlementState.grantsPaidAccess)
    }

    func testStoreKitPurchaseWinsWhileTheWebhookIsStillCatchingUp() async {
        let service = LocalWatchAppService(directory: directory)
        let remote = FakeEntitlementRemote()
        remote.summary = RemoteEntitlementSummary(
            userID: UUID(),
            tier: "free",
            plan: "free",
            offer: "list_price",
            status: "active",
            productID: nil,
            expiresAt: nil,
            trialEndsAt: nil,
            source: "system",
            watchLimit: 10,
            watchCount: 10,
            canAddWatch: false,
            aiScansUsed24h: 0,
            aiScansLimit24h: 5,
            aiScansRemaining24h: 5,
            feedUnlocked: false,
            acceptedInvites: 0
        )
        let stub = StubPurchaseService()
        stub.seed([
            VerifiedPurchase(
                productID: "watchapp.standard.annual",
                isTrial: true,
                expirationDate: Date().addingTimeInterval(86_400),
                originalTransactionID: "tx-pending-webhook"
            )
        ])
        let sync = EntitlementSync(
            remote: remote,
            purchases: stub,
            current: { service.loadSnapshot().entitlementState },
            apply: { service.applyEntitlementState($0) }
        )
        _ = await sync.refresh()
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .standardAnnual)
        XCTAssertTrue(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 4))
    }

    func testServerFreeRevokesAccessWhenStoreKitHasNoPurchase() async {
        let service = LocalWatchAppService(directory: directory)
        var paid = EntitlementState.free()
        paid.startTrial(plan: .standardAnnual)
        service.applyEntitlementState(paid)

        let remote = FakeEntitlementRemote()
        remote.summary = RemoteEntitlementSummary(
            userID: UUID(),
            tier: "free",
            plan: "free",
            offer: "list_price",
            status: "expired",
            productID: "watchapp.standard.annual",
            expiresAt: Date().addingTimeInterval(-60),
            trialEndsAt: nil,
            source: "superwall",
            watchLimit: 10,
            watchCount: 11,
            canAddWatch: false,
            aiScansUsed24h: 0,
            aiScansLimit24h: 5,
            aiScansRemaining24h: 5,
            feedUnlocked: false,
            acceptedInvites: 0
        )
        let sync = EntitlementSync(
            remote: remote,
            purchases: StubPurchaseService(),
            current: { service.loadSnapshot().entitlementState },
            apply: { service.applyEntitlementState($0) }
        )
        _ = await sync.refresh()
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .free)
        XCTAssertFalse(service.loadSnapshot().entitlementState.canAddWatch(currentCount: 10))
    }

    func testDemoWatchesStayOffTheFreeCapAfterEntitlementRefresh() throws {
        let service = LocalWatchAppService(directory: directory)
        service.seedDemoCollection()
        let snapshot = service.loadSnapshot()
        XCTAssertEqual(
            SampleWatchCatalog.ownedWatchCount(
                usedDemoCollection: snapshot.onboarding.usedDemoCollection,
                watches: snapshot.watches
            ),
            0
        )
        XCTAssertTrue(snapshot.entitlementState.canAddWatch(currentCount: 0))
        XCTAssertFalse(EntitlementState.free().canAddWatch(currentCount: 10))
        XCTAssertTrue(EntitlementState.free().canAddWatch(currentCount: 9))
    }

    func testCanceledPlanKeepsPaidAccessUntilExpiry() {
        var state = EntitlementState.free()
        state.plan = .standardAnnual
        state.status = .canceled
        state.expiresAt = Date().addingTimeInterval(3_600)
        XCTAssertTrue(state.canAddWatch(currentCount: 10))
        state.expiresAt = Date().addingTimeInterval(-10)
        XCTAssertFalse(state.canAddWatch(currentCount: 10))
    }

    func testRemoteSummaryDecodesServerPlanNames() throws {
        let json = """
        {"user_id":"11111111-1111-1111-1111-111111111111","tier":"standard","plan":"standard_monthly","offer":"list_price","status":"active","product_id":"watchapp.standard.monthly","expires_at":"2099-01-01T00:00:00Z","trial_ends_at":null,"source":"superwall","watch_limit":null,"owned_watch_count":4,"can_add_watch":true,"accepted_invite_count":0,"feed_unlocked":false,"ai_scans_used_24h":0,"ai_scans_limit_24h":50,"ai_scans_remaining_24h":50}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            guard let date = SupabaseHTTPClient.parseISO8601(raw) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: raw)
            }
            return date
        }
        let summary = try decoder.decode(RemoteEntitlementSummary.self, from: Data(json.utf8))
        let mapped = EntitlementMapping.state(from: summary, preserving: .free())
        XCTAssertEqual(mapped.plan, .standardMonthly)
        XCTAssertEqual(mapped.status, .active)
        XCTAssertTrue(mapped.grantsPaidAccess)
    }

    private func makeCoordinator(
        service: LocalWatchAppService,
        purchases: StubPurchaseService
    ) -> PurchaseCoordinator {
        PurchaseCoordinator(
            purchases: purchases,
            entitlements: EntitlementSync(
                remote: nil,
                purchases: purchases,
                current: { service.loadSnapshot().entitlementState },
                apply: { service.applyEntitlementState($0) }
            ),
            current: { service.loadSnapshot().entitlementState },
            applyPurchase: { purchase in
                guard let next = EntitlementMapping.state(
                    from: purchase,
                    preserving: service.loadSnapshot().entitlementState
                ) else { return }
                service.applyEntitlementState(next)
            }
        )
    }

    private func addWatches(count: Int, to service: LocalWatchAppService) throws {
        for index in 0..<count {
            let reference = SampleWatchCatalog.all[index % SampleWatchCatalog.all.count]
            let identified = reference.identification(confidence: reference.sampleConfidence)
            _ = try service.addWatch(
                WatchDraft(
                    brand: identified.brand,
                    model: identified.model,
                    reference: identified.referenceNumber,
                    costCents: 100_000,
                    identificationStatus: .identified,
                    identificationConfidence: identified.confidence,
                    artworkStyle: identified.artworkStyle,
                    photoPath: nil,
                    estimatedMarketValueCents: identified.estimatedMarketValueCents,
                    historicalSeries: identified.historicalSeries
                )
            )
        }
    }
}

private final class FakeEntitlementRemote: EntitlementRemote, @unchecked Sendable {
    var summary: RemoteEntitlementSummary?
    var error: Error?

    func fetchEntitlementSummary() async throws -> RemoteEntitlementSummary {
        if let error { throw error }
        guard let summary else { throw URLError(.badServerResponse) }
        return summary
    }
}
