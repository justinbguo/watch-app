import Foundation

/// Integer-cent portfolio math for Collection. Values stay in cents; percents use tenths.
enum PortfolioAggregator {
    static func latestValuation(for watchID: UUID, in valuations: [WatchValuation]) -> WatchValuation? {
        valuations
            .filter { $0.watchID == watchID }
            .max(by: { $0.valuedAt < $1.valuedAt })
    }

    static func latestByWatch(_ valuations: [WatchValuation]) -> [UUID: WatchValuation] {
        Dictionary(valuations.map { ($0.watchID, $0) }) { $0.valuedAt < $1.valuedAt ? $1 : $0 }
    }

    static func series(for watchID: UUID, in valuations: [WatchValuation]) -> [WatchValuation] {
        valuations
            .filter { $0.watchID == watchID }
            .sorted { $0.valuedAt < $1.valuedAt }
    }

    static func totals(watches: [Watch], valuations: [WatchValuation]) -> PortfolioTotals {
        let latest = latestByWatch(valuations)
        let valueCents = watches.reduce(0) { $0 + (latest[$1.id]?.estimatedValueCents ?? 0) }
        let costCents = watches.reduce(0) { $0 + ($1.costCents ?? 0) }
        // The cost of a watch with no estimate is not a loss.
        let pricedCostCents = watches.reduce(0) { $0 + (latest[$1.id] == nil ? 0 : $1.costCents ?? 0) }
        return PortfolioTotals(
            valueCents: valueCents,
            costCents: costCents,
            gainLossCents: CurrencyMath.gainLossCents(valueCents: valueCents, costCents: pricedCostCents),
            gainLossTenthsOfPercent: CurrencyMath.gainLossTenthsOfPercent(
                valueCents: valueCents,
                costCents: pricedCostCents
            )
        )
    }

    /// `nil` when the watch has no estimate.
    static func gainLossCents(for watch: Watch, valuations: [WatchValuation]) -> Int? {
        guard let value = latestValuation(for: watch.id, in: valuations)?.estimatedValueCents else { return nil }
        return CurrencyMath.gainLossCents(valueCents: value, costCents: watch.costCents ?? 0)
    }

    static func gainLossTenthsOfPercent(for watch: Watch, valuations: [WatchValuation]) -> Int? {
        guard let value = latestValuation(for: watch.id, in: valuations)?.estimatedValueCents else { return nil }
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

        let sortedDates = days(dates, in: range, now: now, calendar: calendar)

        if sortedDates.isEmpty {
            let totals = totals(watches: watches, valuations: valuations)
            return [PortfolioPoint(date: now, valueCents: totals.valueCents)]
        }

        // Days and samples both run in date order, so each watch's samples are read once.
        let byWatch = Dictionary(grouping: relevant, by: \.watchID).mapValues { samples in
            samples
                .sorted { $0.valuedAt < $1.valuedAt }
                .map { (day: calendar.startOfDay(for: $0.valuedAt), cents: $0.estimatedValueCents) }
        }
        var totals = [Int](repeating: 0, count: sortedDates.count)
        for watch in watches {
            guard let samples = byWatch[watch.id] else { continue }
            var next = 0
            var cents = 0
            for (index, date) in sortedDates.enumerated() {
                while next < samples.count, samples[next].day <= date {
                    cents = samples[next].cents
                    next += 1
                }
                totals[index] += cents
            }
        }
        return zip(sortedDates, totals).map { PortfolioPoint(date: $0, valueCents: $1) }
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
            let latest = latestByWatch(valuations)
            return filtered.sorted { lhs, rhs in
                let left = latest[lhs.id]?.estimatedValueCents ?? 0
                let right = latest[rhs.id]?.estimatedValueCents ?? 0
                if left == right { return lhs.displayName < rhs.displayName }
                return left > right
            }
        case .gainLoss:
            let latest = latestByWatch(valuations)
            func gain(_ watch: Watch) -> Int {
                guard let value = latest[watch.id]?.estimatedValueCents else { return 0 }
                return CurrencyMath.gainLossCents(valueCents: value, costCents: watch.costCents ?? 0)
            }
            return filtered.sorted { lhs, rhs in
                let left = gain(lhs)
                let right = gain(rhs)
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
