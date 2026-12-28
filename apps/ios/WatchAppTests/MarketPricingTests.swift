import XCTest
@testable import WatchApp

final class MarketPricingTests: XCTestCase {
    override func tearDown() {
        MarketPricingCache.reset()
        super.tearDown()
    }

    func testTrimmedMedianDropsIQROutliers() {
        let median = MarketPricingEngine.trimmedMedian([100_00, 102_00, 101_00, 99_00, 100_00, 98_00, 400_00])
        XCTAssertEqual(median, 100_00)
    }

    func testEMA30UsesAlphaPointZeroSix() {
        XCTAssertEqual(MarketPricingEngine.ema(previous: nil, median: 10_000), 10_000)
        XCTAssertEqual(MarketPricingEngine.ema(previous: 10_000, median: 12_000), 10_120)
    }

    func testCarryForwardFillsDeadGaps() {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22))!
        let filled = MarketPricingEngine.carryForward(
            [PricePoint(date: start, valueCents: 108_500)],
            through: end,
            calendar: calendar
        )
        XCTAssertEqual(filled.count, 3)
        XCTAssertEqual(filled.last?.valueCents, 108_500)
    }

    func testSeriesStartsAtWatchAddDateWhenHistoryIsMissing() {
        let calendar = Calendar(identifier: .gregorian)
        let addDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        let older = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let newer = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10))!
        let clipped = MarketPricingEngine.seriesStarting(
            at: addDate,
            from: [
                PricePoint(date: older, valueCents: 100),
                PricePoint(date: newer, valueCents: 120)
            ]
        )
        XCTAssertEqual(clipped.map(\.valueCents), [120])
    }

    func testResolverFallsBackToCatalogWhenRemoteEstimateIsMissing() {
        let identification = SampleWatchCatalog.rolexSubmariner.identification(confidence: 0.9)
        let resolved = MarketPricingResolver.apply(to: identification, estimate: nil)
        XCTAssertEqual(resolved.estimatedMarketValueCents, identification.estimatedMarketValueCents)
        XCTAssertEqual(resolved.historicalSeries, identification.historicalSeries)
    }

    func testResolverOverlaysRemoteMarketValue() {
        let identification = SampleWatchCatalog.rolexSubmariner.identification(confidence: 0.9)
        let estimate = MarketPriceEstimate(
            catalogID: identification.catalogID,
            referenceNumber: identification.referenceNumber,
            valueCents: 1_111_000,
            series: [PricePoint(date: Date(), valueCents: 1_111_000)],
            source: "market"
        )
        let resolved = MarketPricingResolver.apply(to: identification, estimate: estimate)
        XCTAssertEqual(resolved.estimatedMarketValueCents, 1_111_000)
        XCTAssertEqual(resolved.historicalSeries.first?.valueCents, 1_111_000)
    }

    func testWishlistFallsBackToCatalogWhenCacheIsEmpty() {
        let watch = WishlistWatch(sample: SampleWatchCatalog.grandSeikoSnowflake)
        XCTAssertEqual(watch.marketValueCents, SampleWatchCatalog.grandSeikoSnowflake.estimatedMarketValueCents)
    }

    func testWishlistUsesCachedMarketValueForTargetComparison() {
        MarketPricingCache.store(
            MarketPriceEstimate(
                catalogID: SampleWatchCatalog.grandSeikoSnowflake.id,
                referenceNumber: SampleWatchCatalog.grandSeikoSnowflake.referenceNumber,
                valueCents: 600_000,
                series: [],
                source: "market"
            )
        )
        let watch = WishlistWatch(sample: SampleWatchCatalog.grandSeikoSnowflake)
        XCTAssertEqual(watch.marketValueCents, 600_000)
        var form = WishlistForm(item: nil, marketValueCents: 580_000)
        form.targetPrice = "5500"
        XCTAssertEqual(
            form.targetCaption(marketValueCents: watch.marketValueCents),
            "$500 below market value."
        )
    }

    func testClientReturnsNilWhenUnconfiguredFallbackPathIsUsed() async {
        let identification = SampleWatchCatalog.omegaSpeedmaster.identification(confidence: 0.9)
        let resolved = await MarketPricingSync.refreshIdentification(identification, client: nil)
        XCTAssertEqual(resolved.estimatedMarketValueCents, identification.estimatedMarketValueCents)
    }
}
