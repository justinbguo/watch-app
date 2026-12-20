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
