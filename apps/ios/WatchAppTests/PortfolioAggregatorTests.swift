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

    func testPortfolioSeriesUsesTheLatestSampleOfEachDayInAnyInputOrder() {
        let watch = makeWatch(owner: UUID(), brand: "Rolex", cost: 1, createdOffset: 0)
        let valuations = [
            makeValuation(watchID: watch.id, cents: 500, at: "2025-06-03T09:00:00Z"),
            makeValuation(watchID: watch.id, cents: 300, at: "2025-06-01T20:00:00Z"),
            makeValuation(watchID: watch.id, cents: 100, at: "2025-06-01T08:00:00Z"),
            // Two samples at the same instant: the later one in the input wins.
            makeValuation(watchID: watch.id, cents: 700, at: "2025-06-03T09:00:00Z"),
            makeValuation(watchID: watch.id, cents: 200, at: "2025-06-01T12:00:00Z")
        ]
        XCTAssertEqual(
            series([watch], valuations, now: "2025-06-04T12:00:00Z"),
            [point("2025-06-01T00:00:00Z", 300), point("2025-06-03T00:00:00Z", 700), point("2025-06-04T00:00:00Z", 700)]
        )
    }

    func testPortfolioSeriesCountsARepeatedWatchTwice() {
        let owner = UUID()
        let first = makeWatch(owner: owner, brand: "Rolex", cost: 1, createdOffset: 0)
        let second = makeWatch(owner: owner, brand: "Omega", cost: 1, createdOffset: 0)
        let valuations = [
            makeValuation(watchID: first.id, cents: 100, at: "2025-06-01T08:00:00Z"),
            makeValuation(watchID: second.id, cents: 40, at: "2025-06-02T08:00:00Z"),
            makeValuation(watchID: first.id, cents: 90, at: "2025-06-03T08:00:00Z")
        ]
        XCTAssertEqual(
            series([first, second, first], valuations, now: "2025-06-03T12:00:00Z"),
            [point("2025-06-01T00:00:00Z", 200), point("2025-06-02T00:00:00Z", 240), point("2025-06-03T00:00:00Z", 220)]
        )
    }

    func testPortfolioSeriesIgnoresRemovedWatchesAndCountsUnvaluedOnesAsZero() {
        let owner = UUID()
        let valued = makeWatch(owner: owner, brand: "Rolex", cost: 1, createdOffset: 0)
        let unvalued = makeWatch(owner: owner, brand: "Omega", cost: 1, createdOffset: 0)
        let valuations = [
            makeValuation(watchID: UUID(), cents: 9_999, at: "2025-05-20T08:00:00Z"),
            makeValuation(watchID: valued.id, cents: 100, at: "2025-06-01T08:00:00Z")
        ]
        let now = "2025-06-02T12:00:00Z"
        XCTAssertEqual(
            series([valued, unvalued], valuations, now: now),
            [point("2025-06-01T00:00:00Z", 100), point("2025-06-02T00:00:00Z", 100)]
        )
        XCTAssertEqual(series([unvalued], valuations, now: now), [point("2025-06-02T00:00:00Z", 0)])
    }

    /// The chart header shows the last point, so only an empty collection may have none.
    func testPortfolioSeriesIsEmptyOnlyWithoutWatches() {
        let orphan = makeValuation(watchID: UUID(), cents: 100, at: "2025-06-01T08:00:00Z")
        let watch = makeWatch(owner: UUID(), brand: "Rolex", cost: 1, createdOffset: 0)
        for range in PortfolioRange.allCases {
            XCTAssertEqual(series([], [orphan], range: range, now: "2025-06-02T12:00:00Z"), [])
            XCTAssertFalse(series([watch], [], range: range, now: "2025-06-02T12:00:00Z").isEmpty)
        }
        XCTAssertEqual(PortfolioAggregator.totals(watches: [], valuations: [orphan]).valueCents, 0)
    }

    func testPortfolioSeriesBucketsLocalDaysAcrossDaylightSaving() {
        let watch = makeWatch(owner: UUID(), brand: "Rolex", cost: 1, createdOffset: 0)
        let spring = [
            makeValuation(watchID: watch.id, cents: 100, at: "2025-03-08T23:30:00-05:00"),
            makeValuation(watchID: watch.id, cents: 200, at: "2025-03-09T00:30:00-05:00"),
            makeValuation(watchID: watch.id, cents: 300, at: "2025-03-09T23:30:00-04:00")
        ]
        XCTAssertEqual(
            series([watch], spring, now: "2025-03-10T12:00:00-04:00", zone: "America/New_York"),
            [point("2025-03-08T00:00:00-05:00", 100), point("2025-03-09T00:00:00-05:00", 300), point("2025-03-10T00:00:00-04:00", 300)]
        )
        // 1:30 happens twice on the day the clocks go back.
        let autumn = [
            makeValuation(watchID: watch.id, cents: 500, at: "2025-11-02T01:30:00-05:00"),
            makeValuation(watchID: watch.id, cents: 400, at: "2025-11-02T01:30:00-04:00")
        ]
        XCTAssertEqual(
            series([watch], autumn, now: "2025-11-03T12:00:00-05:00", zone: "America/New_York"),
            [point("2025-11-02T00:00:00-04:00", 500), point("2025-11-03T00:00:00-05:00", 500)]
        )
    }

    func testPortfolioSeriesRangeStartsAtTheLastPointBeforeIt() {
        let watch = makeWatch(owner: UUID(), brand: "Rolex", cost: 1, createdOffset: 0)
        let valuations = [
            makeValuation(watchID: watch.id, cents: 100, at: "2025-01-10T08:00:00Z"),
            makeValuation(watchID: watch.id, cents: 200, at: "2025-04-10T08:00:00Z"),
            makeValuation(watchID: watch.id, cents: 300, at: "2025-05-15T08:00:00Z")
        ]
        let now = "2025-06-15T12:00:00Z"
        XCTAssertEqual(
            series([watch], valuations, range: .oneMonth, now: now),
            [point("2025-04-10T00:00:00Z", 200), point("2025-05-15T00:00:00Z", 300), point("2025-06-15T00:00:00Z", 300)]
        )
        XCTAssertEqual(
            series([watch], Array(valuations.prefix(2)), range: .oneMonth, now: now),
            [point("2025-04-10T00:00:00Z", 200), point("2025-06-15T00:00:00Z", 200)]
        )
    }

    /// Seeded data with repeated watches, orphan and future samples, unvalued watches,
    /// same-day and same-instant samples, and two DST changes.
    func testPortfolioSeriesMatchesAPerDayLookup() {
        var seed: UInt64 = 0x1057
        func next(_ bound: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % UInt64(bound))
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = instant("2025-11-20T15:00:00Z")
        for _ in 0..<50 {
            let owned = (0...next(5)).map { _ in makeWatch(owner: UUID(), brand: "Rolex", cost: 1, createdOffset: 0) }
            let watches = owned + (next(3) == 0 ? [owned[0]] : [])
            let ids = owned.map(\.id) + [UUID()]
            let valuations = (0..<next(40)).map { _ in
                // A 6 h grid over about 500 days makes samples share days and instants.
                let hours = (next(2_000) - 20) * 6
                return makeValuation(
                    watchID: ids[next(ids.count)],
                    cents: next(1_000_000),
                    date: now.addingTimeInterval(-TimeInterval(hours * 3_600))
                )
            }
            for range in PortfolioRange.allCases {
                XCTAssertEqual(
                    PortfolioAggregator.portfolioSeries(
                        watches: watches, valuations: valuations, range: range, now: now, calendar: calendar
                    ),
                    perDaySeries(watches, valuations, range: range, now: now, calendar: calendar),
                    "\(range)"
                )
            }
        }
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

    private func instant(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    private func point(_ day: String, _ cents: Int) -> PortfolioPoint {
        PortfolioPoint(date: instant(day), valueCents: cents)
    }

    private func series(
        _ watches: [Watch],
        _ valuations: [WatchValuation],
        range: PortfolioRange = .all,
        now: String,
        zone: String = "UTC"
    ) -> [PortfolioPoint] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return PortfolioAggregator.portfolioSeries(
            watches: watches,
            valuations: valuations,
            range: range,
            now: instant(now),
            calendar: calendar
        )
    }

    /// The earlier implementation: each day sums every watch's last sample on or before it.
    private func perDaySeries(
        _ watches: [Watch],
        _ valuations: [WatchValuation],
        range: PortfolioRange,
        now: Date,
        calendar: Calendar
    ) -> [PortfolioPoint] {
        guard !watches.isEmpty else { return [] }
        let ids = Set(watches.map(\.id))
        var days = Set(valuations.filter { ids.contains($0.watchID) }.map { calendar.startOfDay(for: $0.valuedAt) })
        days.insert(calendar.startOfDay(for: now))
        var sorted = days.sorted()
        if let start = range.startDate(relativeTo: now, calendar: calendar) {
            let startDay = calendar.startOfDay(for: start)
            let prior = sorted.last { $0 < startDay }
            sorted = (prior.map { [$0] } ?? []) + sorted.filter { $0 >= startDay }
        }
        return sorted.map { day in
            let value = watches.reduce(0) { total, watch in
                let sample = PortfolioAggregator.series(for: watch.id, in: valuations)
                    .last { calendar.startOfDay(for: $0.valuedAt) <= day }
                return total + (sample?.estimatedValueCents ?? 0)
            }
            return PortfolioPoint(date: day, valueCents: value)
        }
    }

    private func makeValuation(watchID: UUID, cents: Int, at iso: String) -> WatchValuation {
        makeValuation(watchID: watchID, cents: cents, date: instant(iso))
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
