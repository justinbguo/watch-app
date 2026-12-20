import Foundation

/// Integer-cent portfolio math for Collection. Values stay in cents; percents use tenths.
enum PortfolioAggregator {
    static func latestValuation(for watchID: UUID, in valuations: [WatchValuation]) -> WatchValuation? {
        valuations
            .filter { $0.watchID == watchID }
            .max(by: { $0.valuedAt < $1.valuedAt })
    }

    static func series(for watchID: UUID, in valuations: [WatchValuation]) -> [WatchValuation] {
        valuations
            .filter { $0.watchID == watchID }
            .sorted { $0.valuedAt < $1.valuedAt }
    }

    static func totals(watches: [Watch], valuations: [WatchValuation]) -> PortfolioTotals {
        let valueCents = watches.reduce(0) { partial, watch in
            partial + (latestValuation(for: watch.id, in: valuations)?.estimatedValueCents ?? 0)
        }
        let costCents = watches.reduce(0) { $0 + ($1.costCents ?? 0) }
        return PortfolioTotals(
            valueCents: valueCents,
            costCents: costCents,
            gainLossCents: CurrencyMath.gainLossCents(valueCents: valueCents, costCents: costCents),
            gainLossTenthsOfPercent: CurrencyMath.gainLossTenthsOfPercent(
                valueCents: valueCents,
                costCents: costCents
            )
        )
    }

    static func gainLossCents(for watch: Watch, valuations: [WatchValuation]) -> Int {
        let value = latestValuation(for: watch.id, in: valuations)?.estimatedValueCents ?? 0
        return CurrencyMath.gainLossCents(valueCents: value, costCents: watch.costCents ?? 0)
    }

    static func gainLossTenthsOfPercent(for watch: Watch, valuations: [WatchValuation]) -> Int? {
        let value = latestValuation(for: watch.id, in: valuations)?.estimatedValueCents ?? 0
        return CurrencyMath.gainLossTenthsOfPercent(valueCents: value, costCents: watch.costCents ?? 0)
    }

    /// Combined collection value at each valuation date. A watch contributes 0 until its first sample.
    static func portfolioSeries(
        watches: [Watch],
        valuations: [WatchValuation],
        range: PortfolioRange,
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [PortfolioPoint] {
        guard !watches.isEmpty else { return [] }

        let watchIDs = Set(watches.map(\.id))
        let relevant = valuations.filter { watchIDs.contains($0.watchID) }
        // Bucket to calendar days so watches added seconds apart share one portfolio point.
        var dates = Set(relevant.map { calendar.startOfDay(for: $0.valuedAt) })
        dates.insert(calendar.startOfDay(for: now))

        var sortedDates = dates.sorted()
        if let start = range.startDate(relativeTo: now, calendar: calendar) {
            let startDay = calendar.startOfDay(for: start)
            let prior = sortedDates.last(where: { $0 < startDay })
            sortedDates = sortedDates.filter { $0 >= startDay }
            if let prior, sortedDates.first != prior {
                sortedDates.insert(prior, at: 0)
            }
        }

        if sortedDates.isEmpty {
            let totals = totals(watches: watches, valuations: valuations)
            return [PortfolioPoint(date: now, valueCents: totals.valueCents)]
        }

        return sortedDates.map { date in
            let value = watches.reduce(0) { partial, watch in
                partial + valueOnOrBefore(date, watchID: watch.id, valuations: relevant, calendar: calendar)
            }
            return PortfolioPoint(date: date, valueCents: value)
        }
    }

    static func valueOnOrBefore(
        _ date: Date,
        watchID: UUID,
        valuations: [WatchValuation],
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Int {
        let series = series(for: watchID, in: valuations)
        let day = calendar.startOfDay(for: date)
        if let match = series.last(where: { calendar.startOfDay(for: $0.valuedAt) <= day }) {
            return match.estimatedValueCents
        }
        return 0
    }

    static func sortedWatches(
        _ watches: [Watch],
        valuations: [WatchValuation],
        sort: CollectionSort,
        query: String
    ) -> [Watch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered: [Watch]
        if trimmed.isEmpty {
            filtered = watches
        } else {
            filtered = watches.filter { watch in
                let haystack = [watch.brand, watch.model, watch.reference]
                    .compactMap { $0 }
                    .joined(separator: " ")
                return haystack.localizedCaseInsensitiveContains(trimmed)
            }
        }

        switch sort {
        case .value:
            return filtered.sorted { lhs, rhs in
                let left = latestValuation(for: lhs.id, in: valuations)?.estimatedValueCents ?? 0
                let right = latestValuation(for: rhs.id, in: valuations)?.estimatedValueCents ?? 0
                if left == right { return lhs.displayName < rhs.displayName }
                return left > right
            }
        case .gainLoss:
            return filtered.sorted { lhs, rhs in
                let left = gainLossCents(for: lhs, valuations: valuations)
                let right = gainLossCents(for: rhs, valuations: valuations)
                if left == right { return lhs.displayName < rhs.displayName }
                return left > right
            }
        case .recentlyAdded:
            return filtered.sorted { $0.createdAt > $1.createdAt }
        case .brand:
            return filtered.sorted { lhs, rhs in
                let left = (lhs.brand ?? lhs.displayName).localizedLowercase
                let right = (rhs.brand ?? rhs.displayName).localizedLowercase
                if left == right { return lhs.displayName < rhs.displayName }
                return left < right
            }
        }
    }

    static func nearestPoint(to date: Date, in points: [PortfolioPoint]) -> PortfolioPoint? {
        points.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) })
    }
}
