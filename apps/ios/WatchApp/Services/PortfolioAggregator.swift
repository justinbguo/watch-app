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
        let samples = Dictionary(grouping: valuations.lazy.filter { watchIDs.contains($0.watchID) }, by: \.watchID)
        // Each sample adds its step from the watch's previous value, so one running
        // total gives the collection value on any day.
        // Days bucket samples so watches added seconds apart share one point.
        var changeByDay = [calendar.startOfDay(for: now): 0]
        for watch in watches {
            var previous = 0
            for sample in (samples[watch.id] ?? []).sorted(by: { $0.valuedAt < $1.valuedAt }) {
                changeByDay[calendar.startOfDay(for: sample.valuedAt), default: 0] += sample.estimatedValueCents - previous
                previous = sample.estimatedValueCents
            }
        }

        var total = 0
        let points = changeByDay.sorted { $0.key < $1.key }.map { day, change in
            total += change
            return PortfolioPoint(date: day, valueCents: total)
        }
        guard let start = range.startDate(relativeTo: now, calendar: calendar) else { return points }
        let startDay = calendar.startOfDay(for: start)
        // Keep the last point before the range so the line starts at the edge.
        let firstVisible = points.firstIndex { $0.date >= startDay } ?? points.endIndex
        return Array(points[max(0, firstVisible - 1)...])
    }

    /// One watch's market history, bucketed to days and trimmed to a chart range.
    static func marketSeries(
        _ history: [PricePoint],
        range: PortfolioRange,
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [PortfolioPoint] {
        let valueByDay = Dictionary(
            history.map { (calendar.startOfDay(for: $0.date), $0.valueCents) },
            uniquingKeysWith: { _, latest in latest }
        )
        return days(Set(valueByDay.keys), in: range, now: now, calendar: calendar).compactMap { day in
            valueByDay[day].map { PortfolioPoint(date: day, valueCents: $0) }
        }
    }

    /// Days inside the range, plus the last one before it so the line starts at the edge.
    private static func days(
        _ dates: Set<Date>,
        in range: PortfolioRange,
        now: Date,
        calendar: Calendar
    ) -> [Date] {
        let sorted = dates.sorted()
        guard let start = range.startDate(relativeTo: now, calendar: calendar) else { return sorted }
        let startDay = calendar.startOfDay(for: start)
        let visible = sorted.filter { $0 >= startDay }
        guard let prior = sorted.last(where: { $0 < startDay }) else { return visible }
        return [prior] + visible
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
