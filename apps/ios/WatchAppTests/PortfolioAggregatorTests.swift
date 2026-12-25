import XCTest
@testable import WatchApp

final class PortfolioAggregatorTests: XCTestCase {
    func testTotalsUseIntegerCentsAndPercent() {
        let owner = UUID()
        let first = makeWatch(owner: owner, brand: "Rolex", cost: 980_000, createdOffset: 0)
        let second = makeWatch(owner: owner, brand: "Omega", cost: 600_000, createdOffset: 1)
        let valuations = [
            makeValuation(watchID: first.id, cents: 1_085_000, daysAgo: 0),
            makeValuation(watchID: second.id, cents: 640_000, daysAgo: 0)
        ]

        let totals = PortfolioAggregator.totals(watches: [first, second], valuations: valuations)
        XCTAssertEqual(totals.valueCents, 1_725_000)
        XCTAssertEqual(totals.costCents, 1_580_000)
        XCTAssertEqual(totals.gainLossCents, 145_000)
        XCTAssertEqual(totals.gainLossTenthsOfPercent, 91)
        XCTAssertEqual(CurrencyMath.formatPercent(tenthsOfPercent: 91), "+9.1%")
    }

    func testPortfolioSeriesSumsWatchesAndHonorsRange() {
        let owner = UUID()
        let watch = makeWatch(owner: owner, brand: "Rolex", cost: 980_000, createdOffset: 0)
        let now = Date()
        let calendar = Calendar(identifier: .gregorian)
        let valuations = [
            makeValuation(watchID: watch.id, cents: 1_000_000, date: calendar.date(byAdding: .month, value: -10, to: now)!),
            makeValuation(watchID: watch.id, cents: 1_040_000, date: calendar.date(byAdding: .month, value: -2, to: now)!),
            makeValuation(watchID: watch.id, cents: 1_085_000, date: now)
        ]

        let all = PortfolioAggregator.portfolioSeries(
            watches: [watch],
            valuations: valuations,
            range: .all,
            now: now,
            calendar: calendar
        )
        XCTAssertGreaterThanOrEqual(all.count, 3)
        XCTAssertEqual(all.last?.valueCents, 1_085_000)
        XCTAssertEqual(all.first?.valueCents, 1_000_000)

        let oneMonth = PortfolioAggregator.portfolioSeries(
            watches: [watch],
            valuations: valuations,
            range: .oneMonth,
            now: now,
            calendar: calendar
        )
        XCTAssertFalse(oneMonth.contains(where: { $0.valueCents == 1_000_000 && $0.date < calendar.date(byAdding: .month, value: -1, to: now)! }))
        XCTAssertEqual(oneMonth.last?.valueCents, 1_085_000)
        XCTAssertLessThan(oneMonth.count, all.count)
    }

    func testMarketSeriesTrimsToTheRangeAndKeepsTheLastValue() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        let history = SampleWatchCatalog.twelveMonthSeries(endingAt: 580_000, seed: "snowflake", now: now)
        let all = PortfolioAggregator.marketSeries(history, range: .all, now: now)
        let quarter = PortfolioAggregator.marketSeries(history, range: .threeMonths, now: now)
        XCTAssertEqual(all.count, 13)
        XCTAssertEqual(all.last?.valueCents, 580_000)
        XCTAssertEqual(quarter.last, all.last)
        XCTAssertLessThan(quarter.count, all.count)
        XCTAssertGreaterThanOrEqual(quarter.count, 4)
        XCTAssertTrue(PortfolioAggregator.marketSeries([], range: .all, now: now).isEmpty)
    }

    func testPortfolioSeriesBucketsSameDayWatchesTogether() {
        let owner = UUID()
        let first = makeWatch(owner: owner, brand: "Rolex", cost: 980_000, createdOffset: 0)
        let second = makeWatch(owner: owner, brand: "Omega", cost: 600_000, createdOffset: 0)
        let calendar = Calendar(identifier: .gregorian)
        let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: Date()) ?? Date()
        let valuations = [
            makeValuation(watchID: first.id, cents: 1_085_000, date: morning),
            makeValuation(watchID: second.id, cents: 640_000, date: evening)
        ]

        let series = PortfolioAggregator.portfolioSeries(
            watches: [first, second],
            valuations: valuations,
            range: .all,
            now: evening,
            calendar: calendar
        )
        XCTAssertEqual(series.last?.valueCents, 1_725_000)
        XCTAssertFalse(series.contains(where: { $0.valueCents == 1_085_000 }))
    }

    func testSortAndSearch() {
        let owner = UUID()
        let rolex = makeWatch(owner: owner, brand: "Rolex", model: "Submariner", cost: 980_000, createdOffset: 2)
        let omega = makeWatch(owner: owner, brand: "Omega", model: "Speedmaster", cost: 600_000, createdOffset: 0)
        let tudor = makeWatch(owner: owner, brand: "Tudor", model: "Black Bay 58", cost: 300_000, createdOffset: 1)
        let valuations = [
            makeValuation(watchID: rolex.id, cents: 1_085_000, daysAgo: 0),
            makeValuation(watchID: omega.id, cents: 640_000, daysAgo: 0),
            makeValuation(watchID: tudor.id, cents: 365_000, daysAgo: 0)
        ]
        let watches = [rolex, omega, tudor]

        let byValue = PortfolioAggregator.sortedWatches(watches, valuations: valuations, sort: .value, query: "")
        XCTAssertEqual(byValue.map(\.brand), ["Rolex", "Omega", "Tudor"])

        let byBrand = PortfolioAggregator.sortedWatches(watches, valuations: valuations, sort: .brand, query: "")
        XCTAssertEqual(byBrand.map(\.brand), ["Omega", "Rolex", "Tudor"])

        let byRecent = PortfolioAggregator.sortedWatches(watches, valuations: valuations, sort: .recentlyAdded, query: "")
        XCTAssertEqual(byRecent.map(\.brand), ["Omega", "Tudor", "Rolex"])

        let searched = PortfolioAggregator.sortedWatches(watches, valuations: valuations, sort: .brand, query: "speed")
        XCTAssertEqual(searched.map(\.brand), ["Omega"])
    }

    func testRangeLabelsStayInSentenceCase() {
        XCTAssertEqual(PortfolioChartFormatting.rangeLabel(for: .oneMonth), "Past month")
        XCTAssertEqual(PortfolioChartFormatting.rangeLabel(for: .threeMonths), "Past 3 months")
        XCTAssertEqual(PortfolioChartFormatting.rangeLabel(for: .sixMonths), "Past 6 months")
        XCTAssertEqual(PortfolioChartFormatting.rangeLabel(for: .oneYear), "Past year")
        XCTAssertEqual(PortfolioChartFormatting.rangeLabel(for: .all), "All time")
    }

    func testDeltaLineUsesSignedDollarsAndPercent() {
        XCTAssertEqual(
            PortfolioChartFormatting.deltaLine(cents: 105_000, tenthsOfPercent: 107),
            "+$1,050 (+10.7%)"
        )
        XCTAssertEqual(
            PortfolioChartFormatting.deltaLine(cents: -250_000, tenthsOfPercent: -25),
            "-$2,500 (-2.5%)"
        )
        XCTAssertEqual(
            PortfolioChartFormatting.deltaLine(cents: 0, tenthsOfPercent: 0),
            "$0 (0.0%)"
        )
        XCTAssertEqual(
            PortfolioChartFormatting.deltaLine(cents: 12_000, tenthsOfPercent: nil),
            "+$120"
        )
    }

    func testDeltaUsesRangeStartAndScrubbedPoint() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let mid = start.addingTimeInterval(86_400)
        let end = start.addingTimeInterval(172_800)
        let points = [
            PortfolioPoint(date: start, valueCents: 1_000_000),
            PortfolioPoint(date: mid, valueCents: 1_050_000),
            PortfolioPoint(date: end, valueCents: 1_100_000)
        ]

        XCTAssertEqual(PortfolioChartFormatting.deltaCents(in: points, selected: nil), 100_000)
        XCTAssertEqual(PortfolioChartFormatting.deltaTenthsOfPercent(in: points, selected: nil), 100)
        XCTAssertFalse(PortfolioChartFormatting.isNegative(in: points))

        let scrubbed = points[1]
        XCTAssertEqual(PortfolioChartFormatting.deltaCents(in: points, selected: scrubbed), 50_000)
        XCTAssertEqual(PortfolioChartFormatting.deltaTenthsOfPercent(in: points, selected: scrubbed), 50)
        XCTAssertEqual(
            PortfolioChartFormatting.displayedValueCents(in: points, selected: scrubbed, fallbackCents: 0),
            1_050_000
        )
        XCTAssertEqual(
            PortfolioChartFormatting.displayedValueCents(in: points, selected: nil, fallbackCents: 42),
            1_100_000
        )
    }

    func testNegativeRangeAndZeroBaseline() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let down = [
            PortfolioPoint(date: start, valueCents: 800_000),
            PortfolioPoint(date: start.addingTimeInterval(86_400), valueCents: 720_000)
        ]
        XCTAssertTrue(PortfolioChartFormatting.isNegative(in: down))
        XCTAssertEqual(PortfolioChartFormatting.deltaCents(in: down, selected: nil), -80_000)
        XCTAssertEqual(PortfolioChartFormatting.deltaTenthsOfPercent(in: down, selected: nil), -100)

        let zeroStart = [
            PortfolioPoint(date: start, valueCents: 0),
            PortfolioPoint(date: start.addingTimeInterval(86_400), valueCents: 50_000)
        ]
        XCTAssertNil(PortfolioChartFormatting.deltaTenthsOfPercent(in: zeroStart, selected: nil))
        XCTAssertEqual(PortfolioChartFormatting.deltaCents(in: zeroStart, selected: nil), 50_000)
    }

    func testScrubIndexAndNearestPoint() {
        XCTAssertEqual(PortfolioChartFormatting.index(atX: 0, width: 100, count: 5), 0)
        XCTAssertEqual(PortfolioChartFormatting.index(atX: 100, width: 100, count: 5), 4)
        XCTAssertEqual(PortfolioChartFormatting.index(atX: 50, width: 100, count: 5), 2)
        XCTAssertEqual(PortfolioChartFormatting.index(atX: -10, width: 100, count: 5), 0)
        XCTAssertEqual(PortfolioChartFormatting.index(atX: 140, width: 100, count: 5), 4)
        XCTAssertNil(PortfolioChartFormatting.index(atX: 10, width: 0, count: 5))
        XCTAssertEqual(PortfolioChartFormatting.index(atX: 20, width: 80, count: 1), 0)

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let points = [
            PortfolioPoint(date: start, valueCents: 1),
            PortfolioPoint(date: start.addingTimeInterval(100), valueCents: 2),
            PortfolioPoint(date: start.addingTimeInterval(200), valueCents: 3)
        ]
        XCTAssertEqual(
            PortfolioChartFormatting.nearestIndex(to: start.addingTimeInterval(140), in: points),
            1
        )
        XCTAssertEqual(
            PortfolioAggregator.nearestPoint(to: start.addingTimeInterval(140), in: points)?.valueCents,
            2
        )
    }

    func testScrubDateLabelUsesAStableEnglishFormat() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = Date(timeIntervalSince1970: 1_704_067_200) // 2024-01-01 00:00:00 UTC
        XCTAssertEqual(
            PortfolioChartFormatting.scrubDateLabel(date, calendar: calendar),
            "Jan 1, 2024"
        )
    }

    private func makeWatch(
        owner: UUID,
        brand: String,
        model: String = "Model",
        cost: Int,
        createdOffset: Int
    ) -> Watch {
        let created = Date().addingTimeInterval(TimeInterval(-createdOffset * 86_400))
        return Watch(
            id: UUID(),
            userID: owner,
            brand: brand,
            model: model,
            reference: "REF",
            costCents: cost,
            currencyCode: CurrencyMath.usd,
            monthBought: created,
            hasBox: true,
            hasPapers: true,
            condition: "excellent",
            personalNotes: nil,
            photoPaths: [],
            artworkStyle: .generic,
            identificationStatus: .identified,
            identificationConfidence: 0.9,
            createdAt: created,
            updatedAt: created
        )
    }

    private func makeValuation(watchID: UUID, cents: Int, daysAgo: Int) -> WatchValuation {
        makeValuation(watchID: watchID, cents: cents, date: Date().addingTimeInterval(TimeInterval(-daysAgo * 86_400)))
    }

    private func makeValuation(watchID: UUID, cents: Int, date: Date) -> WatchValuation {
        WatchValuation(
            id: UUID(),
            watchID: watchID,
            valuedAt: date,
            estimatedValueCents: cents,
            currency: CurrencyMath.usd,
            source: "sample",
            isSample: true,
            createdAt: date
        )
    }
}
