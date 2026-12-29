import Foundation

struct WatchReference: Identifiable, Codable, Hashable {
    var id: String
    var parentReferenceID: String?
    var catalogID: String?
    var brand: String
    var model: String
    var referenceNumber: String
    var retailMsrpCents: Int?
    var liquidityTier: LiquidityTier
    var lastRefreshedAt: Date?
    var createdAt: Date
    var updatedAt: Date
    var modelID: String? = nil
    var dialColor: String? = nil
    var caseMaterial: String? = nil
    var sizeMillimeters: Double? = nil
    var years: String? = nil

    enum LiquidityTier: String, Codable, Hashable {
        case high
        case medium
        case low
    }

    enum CodingKeys: String, CodingKey {
        case id
        case parentReferenceID = "parent_reference_id"
        case catalogID = "catalog_id"
        case brand
        case model
        case referenceNumber = "reference_number"
        case retailMsrpCents = "retail_msrp_usd"
        case liquidityTier = "liquidity_tier"
        case lastRefreshedAt = "last_refreshed_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case modelID = "model_id"
        case dialColor = "dial_color"
        case caseMaterial = "case_material"
        case sizeMillimeters = "size_mm"
        case years
    }

    init(
        id: String,
        parentReferenceID: String?,
        catalogID: String?,
        brand: String,
        model: String,
        referenceNumber: String,
        retailMsrpCents: Int?,
        liquidityTier: LiquidityTier,
        lastRefreshedAt: Date?,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.parentReferenceID = parentReferenceID
        self.catalogID = catalogID
        self.brand = brand
        self.model = model
        self.referenceNumber = referenceNumber
        self.retailMsrpCents = retailMsrpCents
        self.liquidityTier = liquidityTier
        self.lastRefreshedAt = lastRefreshedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        parentReferenceID = try container.decodeIfPresent(String.self, forKey: .parentReferenceID)
        catalogID = try container.decodeIfPresent(String.self, forKey: .catalogID)
        brand = try container.decode(String.self, forKey: .brand)
        model = try container.decode(String.self, forKey: .model)
        referenceNumber = try container.decode(String.self, forKey: .referenceNumber)
        retailMsrpCents = try MarketPricingDecoding.centsIfPresent(container, forKey: .retailMsrpCents)
        liquidityTier = try container.decode(LiquidityTier.self, forKey: .liquidityTier)
        lastRefreshedAt = try MarketPricingDecoding.dateIfPresent(container, forKey: .lastRefreshedAt)
        createdAt = try MarketPricingDecoding.date(container, forKey: .createdAt)
        updatedAt = try MarketPricingDecoding.date(container, forKey: .updatedAt)
        modelID = try container.decodeIfPresent(String.self, forKey: .modelID)
        dialColor = try container.decodeIfPresent(String.self, forKey: .dialColor)
        caseMaterial = try container.decodeIfPresent(String.self, forKey: .caseMaterial)
        // PostgREST can send `numeric` as a string. Nothing here needs the size, so it must not fail the row.
        sizeMillimeters = try? container.decodeIfPresent(Double.self, forKey: .sizeMillimeters)
        years = try container.decodeIfPresent(String.self, forKey: .years)
    }
}

struct WatchPriceComp: Identifiable, Codable, Hashable {
    var id: UUID
    var referenceID: String
    var compType: CompType
    var source: Source
    var priceCents: Int
    var observedAt: Date
    var condition: String?
    var boxPapers: String?
    var isOutlier: Bool
    var isDuplicate: Bool
    var isGhost: Bool
    var rawMetadata: [String: String]
    var normalizedMetadata: [String: String]
    var createdAt: Date

    enum CompType: String, Codable, Hashable {
        case confirmedSold = "confirmed_sold"
        case askingRemoved = "asking_removed"
    }

    enum Source: String, Codable, Hashable {
        case webSearch = "web_search"
        case ebaySold = "ebay_sold"
        case redditWatchexchange = "reddit_watchexchange"
        case auction
        case seed
    }

    enum CodingKeys: String, CodingKey {
        case id
        case referenceID = "reference_id"
        case compType = "comp_type"
        case source
        case priceCents = "price_usd"
        case observedAt = "observed_at"
        case condition
        case boxPapers = "box_papers"
        case isOutlier = "is_outlier"
        case isDuplicate = "is_duplicate"
        case isGhost = "is_ghost"
        case rawMetadata = "raw_metadata"
        case normalizedMetadata = "normalized_metadata"
        case createdAt = "created_at"
    }
}

struct WatchPriceDaily: Codable, Hashable {
    var referenceID: String
    var pricedOn: Date
    var medianCents: Int
    var smoothedCents: Int
    var p25Cents: Int?
    var p75Cents: Int?
    var compCount30d: Int
    var windowDays: Int
    var confidence: Double
    var rolledUpFrom: String?
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case referenceID = "reference_id"
        case pricedOn = "priced_on"
        case medianCents = "median_usd"
        case smoothedCents = "smoothed_usd"
        case p25Cents = "p25_usd"
        case p75Cents = "p75_usd"
        case compCount30d = "comp_count_30d"
        case windowDays = "window_days"
        case confidence
        case rolledUpFrom = "rolled_up_from"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        referenceID = try container.decode(String.self, forKey: .referenceID)
        pricedOn = try MarketPricingDecoding.date(container, forKey: .pricedOn)
        medianCents = try MarketPricingDecoding.cents(container, forKey: .medianCents)
        smoothedCents = try MarketPricingDecoding.cents(container, forKey: .smoothedCents)
        p25Cents = try MarketPricingDecoding.centsIfPresent(container, forKey: .p25Cents)
        p75Cents = try MarketPricingDecoding.centsIfPresent(container, forKey: .p75Cents)
        compCount30d = try container.decode(Int.self, forKey: .compCount30d)
        windowDays = try container.decode(Int.self, forKey: .windowDays)
        confidence = try container.decode(Double.self, forKey: .confidence)
        rolledUpFrom = try container.decodeIfPresent(String.self, forKey: .rolledUpFrom)
        createdAt = try MarketPricingDecoding.date(container, forKey: .createdAt)
    }
}

enum MarketPricingDecoding {
    static func cents<K: CodingKey>(_ container: KeyedDecodingContainer<K>, forKey key: K) throws -> Int {
        if let value = try? container.decode(Double.self, forKey: key) {
            return MoneyConverter.dollarsToCents(Decimal(value))
        }
        if let value = try? container.decode(String.self, forKey: key),
           let cents = MoneyConverter.dollarStringToCents(value) {
            return cents
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return MoneyConverter.dollarsToCents(Decimal(value))
        }
        throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "Expected USD amount")
    }

    static func centsIfPresent<K: CodingKey>(_ container: KeyedDecodingContainer<K>, forKey key: K) throws -> Int? {
        if container.contains(key), try container.decodeNil(forKey: key) == false {
            return try cents(container, forKey: key)
        }
        return nil
    }

    static func date<K: CodingKey>(_ container: KeyedDecodingContainer<K>, forKey key: K) throws -> Date {
        let raw = try container.decode(String.self, forKey: key)
        if let date = MarketPricingClient.parseDate(raw) { return date }
        throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "Invalid date \(raw)")
    }

    static func dateIfPresent<K: CodingKey>(_ container: KeyedDecodingContainer<K>, forKey key: K) throws -> Date? {
        guard let raw = try container.decodeIfPresent(String.self, forKey: key) else { return nil }
        return MarketPricingClient.parseDate(raw)
    }
}

struct MarketPriceEstimate: Equatable, Sendable {
    var catalogID: String?
    var referenceNumber: String
    var valueCents: Int
    var series: [PricePoint]
    var source: String
}

/// Pure WatchCharts-lite math used by unit tests and offline carry-forward.
enum MarketPricingEngine {
    static let emaAlpha = 0.06
    static let minWindowComps = 5
    static let lastNComps = 10
    static let lastNMin = 3

    struct Comp: Equatable {
        var priceCents: Int
        var observedAt: Date
        var isOutlier: Bool = false
        var isDuplicate: Bool = false
        var isGhost: Bool = false
    }

    static func usable(_ comps: [Comp]) -> [Comp] {
        comps.filter { !$0.isDuplicate && !$0.isGhost && !$0.isOutlier && $0.priceCents > 0 }
    }

    static func percentile(_ sorted: [Int], q: Double) -> Int? {
        guard !sorted.isEmpty else { return nil }
        if sorted.count == 1 { return sorted[0] }
        let clamped = min(1, max(0, q))
        let pos = 1.0 + Double(sorted.count - 1) * clamped
        let lo = Int(floor(pos))
        let hi = Int(ceil(pos))
        let frac = pos - Double(lo)
        let a = sorted[lo - 1]
        let b = sorted[hi - 1]
        return Int((Double(a) + (Double(b) - Double(a)) * frac).rounded())
    }

    static func trimmedPrices(_ prices: [Int]) -> [Int] {
        let sorted = prices.sorted()
        guard sorted.count >= 5,
              let q1 = percentile(sorted, q: 0.25),
              let q3 = percentile(sorted, q: 0.75) else {
            return sorted
        }
        let iqr = q3 - q1
        let lo = q1 - Int((1.5 * Double(iqr)).rounded())
        let hi = q3 + Int((1.5 * Double(iqr)).rounded())
        let kept = sorted.filter { $0 >= lo && $0 <= hi }
        return kept.isEmpty ? sorted : kept
    }

    static func trimmedMedian(_ prices: [Int]) -> Int? {
        percentile(trimmedPrices(prices), q: 0.5)
    }

    static func ema(previous: Int?, median: Int) -> Int {
        guard let previous else { return median }
        let smoothed = emaAlpha * Double(median) + (1 - emaAlpha) * Double(previous)
        return Int(smoothed.rounded())
    }

    /// Carry the latest known point forward so a chart never has a dead gap.
    static func carryForward(_ series: [PricePoint], through end: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> [PricePoint] {
        guard let last = series.last else { return [] }
        var points = series
        var day = calendar.startOfDay(for: last.date)
        let endDay = calendar.startOfDay(for: end)
        while let next = calendar.date(byAdding: .day, value: 1, to: day), next <= endDay {
            points.append(PricePoint(date: next, valueCents: last.valueCents))
            day = next
        }
        return points
    }

    /// Collection curves start at the watch add-date when older history was never seeded.
    static func seriesStarting(at addDate: Date, from series: [PricePoint]) -> [PricePoint] {
        let start = Calendar(identifier: .gregorian).startOfDay(for: addDate)
        let clipped = series.filter { $0.date >= start }
        if clipped.isEmpty, let last = series.last {
            return [PricePoint(date: start, valueCents: last.valueCents)]
        }
        return clipped
    }

    static func fallbackEstimate(catalogID: String?, reference: String, localCents: Int, now: Date = Date()) -> MarketPriceEstimate {
        let seed = catalogID ?? reference
        return MarketPriceEstimate(
            catalogID: catalogID,
            referenceNumber: reference,
            valueCents: localCents,
            series: SampleWatchCatalog.twelveMonthSeries(endingAt: localCents, seed: seed, now: now),
            source: "catalog"
        )
    }
}

/// In-memory overlay of remote market values. Catalog estimates remain the offline fallback.
enum MarketPricingCache {
    private static let lock = NSLock()
    private static var estimates: [String: MarketPriceEstimate] = [:]

    static func reset() {
        lock.lock()
        estimates = [:]
        lock.unlock()
    }

    static func store(_ estimate: MarketPriceEstimate) {
        lock.lock()
        if let catalogID = estimate.catalogID {
            estimates[catalogID] = estimate
        }
        // Watches without a reference must not share one price.
        if !estimate.referenceNumber.isEmpty {
            estimates[estimate.referenceNumber.lowercased()] = estimate
        }
        lock.unlock()
    }

    static func estimate(catalogID: String?, reference: String?) -> MarketPriceEstimate? {
        lock.lock()
        defer { lock.unlock() }
        if let catalogID, let hit = estimates[catalogID] { return hit }
        if let reference, !reference.isEmpty, let hit = estimates[reference.lowercased()] { return hit }
        return nil
    }

    static func marketValueCents(catalogID: String?, reference: String?, fallback: Int?) -> Int? {
        estimate(catalogID: catalogID, reference: reference)?.valueCents ?? fallback
    }
}

enum MarketPricingResolver {
    static func apply(
        to identification: WatchIdentificationResult,
        estimate: MarketPriceEstimate?
    ) -> WatchIdentificationResult {
        guard let estimate else { return identification }
        var copy = identification
        copy.estimatedMarketValueCents = estimate.valueCents
        if !estimate.series.isEmpty {
            copy.historicalSeries = estimate.series
        }
        return copy
    }

    static func valuations(
        for watch: Watch,
        estimate: MarketPriceEstimate,
        now: Date = Date()
    ) -> [WatchValuation] {
        let series = MarketPricingEngine.seriesStarting(at: watch.createdAt, from: estimate.series)
        let points = series.isEmpty
            ? [PricePoint(date: now, valueCents: estimate.valueCents)]
            : series
        return points.map { point in
            WatchValuation(
                id: UUID(),
                watchID: watch.id,
                valuedAt: point.date,
                estimatedValueCents: point.valueCents,
                currency: CurrencyMath.usd,
                source: estimate.source,
                isSample: estimate.source == "catalog",
                createdAt: now
            )
        }
    }
}
