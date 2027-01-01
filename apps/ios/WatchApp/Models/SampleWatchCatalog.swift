import Foundation

struct SampleWatchReference: Identifiable, Hashable {
    var id: String
    var brand: String
    var model: String
    var referenceNumber: String
    /// `nil` when no price is known. Every built-in watch has one.
    var estimatedMarketValueCents: Int?
    var artworkStyle: WatchArtworkStyle
    var sampleConfidence: Double
    var photoConfidence: Double
    var movement: String
    var caseSize: String
    /// False for a model that came from the server. Its id is not a catalog id, so it must never be saved as one.
    var isBuiltIn = true
    /// The server's picture. Built-in watches use bundled cutouts.
    var picture: WatchPicture? = nil

    var displayName: String { "\(brand) \(model)" }

    /// For screens that only show built-in watches, which all have a price.
    var builtInValueCents: Int { estimatedMarketValueCents ?? 0 }

    var change30dCents: Int {
        let series = sampleSeries()
        guard series.count >= 2 else { return 0 }
        return series[series.count - 1].valueCents - series[series.count - 2].valueCents
    }

    func identification(confidence: Double, now: Date = Date()) -> WatchIdentificationResult {
        WatchIdentificationResult(
            brand: brand,
            model: model,
            referenceNumber: referenceNumber,
            estimatedMarketValueCents: estimatedMarketValueCents,
            currencyCode: CurrencyMath.usd,
            confidence: confidence,
            historicalSeries: sampleSeries(now: now),
            artworkStyle: artworkStyle,
            catalogID: catalogID
        )
    }

    /// The id to save with a watch.
    var catalogID: String? { isBuiltIn ? id : nil }

    /// Made-up history for the built-in watches only. A server model never shows a history it does not have.
    func sampleSeries(endingAt cents: Int? = nil, now: Date = Date()) -> [PricePoint] {
        guard isBuiltIn, let cents = cents ?? estimatedMarketValueCents else { return [] }
        return SampleWatchCatalog.twelveMonthSeries(endingAt: cents, seed: id, now: now)
    }
}

enum SampleWatchCatalog {
    static let rolexSubmariner = SampleWatchReference(
        id: "rolex-submariner-124060",
        brand: "Rolex",
        model: "Submariner",
        referenceNumber: "124060",
        estimatedMarketValueCents: 1_085_000,
        artworkStyle: .submariner,
        sampleConfidence: 0.96,
        photoConfidence: 0.84,
        movement: "Calibre 3230",
        caseSize: "41 mm"
    )

    static let omegaSpeedmaster = SampleWatchReference(
        id: "omega-speedmaster-professional",
        brand: "Omega",
        model: "Speedmaster Professional",
        referenceNumber: "310.30.42.50.01.001",
        estimatedMarketValueCents: 640_000,
        artworkStyle: .speedmaster,
        sampleConfidence: 0.94,
        photoConfidence: 0.82,
        movement: "Calibre 3861",
        caseSize: "42 mm"
    )

    static let tudorBlackBay58 = SampleWatchReference(
        id: "tudor-black-bay-58",
        brand: "Tudor",
        model: "Black Bay 58",
        referenceNumber: "M79030N-0001",
        estimatedMarketValueCents: 365_000,
        artworkStyle: .blackBay,
        sampleConfidence: 0.93,
        photoConfidence: 0.80,
        movement: "MT5402",
        caseSize: "39 mm"
    )

    static let cartierSantos = SampleWatchReference(
        id: "cartier-santos-medium",
        brand: "Cartier",
        model: "Santos Medium",
        referenceNumber: "WSSA0029",
        estimatedMarketValueCents: 720_000,
        artworkStyle: .santos,
        sampleConfidence: 0.92,
        photoConfidence: 0.79,
        movement: "Calibre 1847 MC",
        caseSize: "35 mm"
    )

    static let seikoSKX = SampleWatchReference(
        id: "seiko-skx007",
        brand: "Seiko",
        model: "SKX007",
        referenceNumber: "SKX007K2",
        estimatedMarketValueCents: 28_000,
        artworkStyle: .skx,
        sampleConfidence: 0.90,
        photoConfidence: 0.76,
        movement: "7S26",
        caseSize: "42 mm"
    )

    static let grandSeikoSnowflake = SampleWatchReference(
        id: "grand-seiko-snowflake",
        brand: "Grand Seiko",
        model: "Snowflake",
        referenceNumber: "SBGA211",
        estimatedMarketValueCents: 580_000,
        artworkStyle: .generic,
        sampleConfidence: 0.91,
        photoConfidence: 0.78,
        movement: "Spring Drive 9R65",
        caseSize: "41 mm"
    )

    static let apRoyalOak = SampleWatchReference(
        id: "ap-royal-oak-15500",
        brand: "Audemars Piguet",
        model: "Royal Oak 15500ST",
        referenceNumber: "15500ST.OO.1220ST.01",
        estimatedMarketValueCents: 3_850_000,
        artworkStyle: .royalOak,
        sampleConfidence: 0.95,
        photoConfidence: 0.83,
        movement: "Calibre 4302",
        caseSize: "41 mm"
    )

    static let breitlingNavitimer = SampleWatchReference(
        id: "breitling-navitimer",
        brand: "Breitling",
        model: "Navitimer B01 Chronograph",
        referenceNumber: "AB0137211C1A1",
        estimatedMarketValueCents: 780_000,
        artworkStyle: .navitimer,
        sampleConfidence: 0.93,
        photoConfidence: 0.81,
        movement: "Breitling 01",
        caseSize: "43 mm"
    )

    static let casioGShock = SampleWatchReference(
        id: "casio-gshock-oak",
        brand: "Casio",
        model: "G-Shock GA-2100",
        referenceNumber: "GA-2100-1A1",
        estimatedMarketValueCents: 9_900,
        artworkStyle: .gshock,
        sampleConfidence: 0.92,
        photoConfidence: 0.80,
        movement: "Carbon Core Guard",
        caseSize: "45 mm"
    )

    static let iwcPortugieser = SampleWatchReference(
        id: "iwc-portugieser",
        brand: "IWC",
        model: "Portugieser Chronograph",
        referenceNumber: "IW371605",
        estimatedMarketValueCents: 745_000,
        artworkStyle: .portugieser,
        sampleConfidence: 0.93,
        photoConfidence: 0.80,
        movement: "Calibre 69355",
        caseSize: "41 mm"
    )

    static let jlcReverso = SampleWatchReference(
        id: "jlc-reverso",
        brand: "Jaeger-LeCoultre",
        model: "Reverso Classic",
        referenceNumber: "Q2548440",
        estimatedMarketValueCents: 690_000,
        artworkStyle: .reverso,
        sampleConfidence: 0.92,
        photoConfidence: 0.79,
        movement: "Calibre 822",
        caseSize: "24 mm"
    )

    static let paneraiLuminor = SampleWatchReference(
        id: "panerai-luminor",
        brand: "Panerai",
        model: "Luminor Marina",
        referenceNumber: "PAM01312",
        estimatedMarketValueCents: 710_000,
        artworkStyle: .luminor,
        sampleConfidence: 0.93,
        photoConfidence: 0.81,
        movement: "P.9010",
        caseSize: "44 mm"
    )

    static let patekNautilus = SampleWatchReference(
        id: "patek-nautilus-5711",
        brand: "Patek Philippe",
        model: "Nautilus 5711/1A",
        referenceNumber: "5711/1A-010",
        estimatedMarketValueCents: 12_400_000,
        artworkStyle: .nautilus,
        sampleConfidence: 0.95,
        photoConfidence: 0.84,
        movement: "Calibre 26-330 S C",
        caseSize: "40 mm"
    )

    static let tagHeuerMonaco = SampleWatchReference(
        id: "tag-heuer-monaco",
        brand: "TAG Heuer",
        model: "Monaco Calibre 11",
        referenceNumber: "CAW211P.FC6356",
        estimatedMarketValueCents: 640_000,
        artworkStyle: .monaco,
        sampleConfidence: 0.92,
        photoConfidence: 0.80,
        movement: "Calibre 11",
        caseSize: "39 mm"
    )

    static let all: [SampleWatchReference] = [
        rolexSubmariner,
        omegaSpeedmaster,
        tudorBlackBay58,
        cartierSantos,
        seikoSKX,
        grandSeikoSnowflake,
        apRoyalOak,
        breitlingNavitimer,
        casioGShock,
        iwcPortugieser,
        jlcReverso,
        paneraiLuminor,
        patekNautilus,
        tagHeuerMonaco
    ]

    static func reference(id: String) -> SampleWatchReference? {
        all.first { $0.id == id }
    }

    /// Seeded Explore Demo / Load Demo Collection watches. These are sample
    /// data, not owned pieces, so they do not count toward the Free cap.
    static let demoCollectionReferences: [SampleWatchReference] = [
        rolexSubmariner,
        omegaSpeedmaster,
        tudorBlackBay58
    ]

    static func demoCollectionKey(brand: String?, model: String?, reference: String?) -> String {
        "\(brand ?? "")|\(model ?? "")|\(reference ?? "")"
    }

    static var demoCollectionKeys: Set<String> {
        Set(demoCollectionReferences.map {
            demoCollectionKey(brand: $0.brand, model: $0.model, reference: $0.referenceNumber)
        })
    }

    static func isDemoCollection(usedDemoCollection: Bool, watches: [Watch]) -> Bool {
        guard usedDemoCollection, !watches.isEmpty else { return false }
        let keys = demoCollectionKeys
        return watches.allSatisfy {
            keys.contains(demoCollectionKey(brand: $0.brand, model: $0.model, reference: $0.reference))
        }
    }

    static func ownedWatchCount(usedDemoCollection: Bool, watches: [Watch]) -> Int {
        isDemoCollection(usedDemoCollection: usedDemoCollection, watches: watches) ? 0 : watches.count
    }

    static func twelveMonthSeries(endingAt valueCents: Int, seed: String, now: Date = Date()) -> [PricePoint] {
        let calendar = Calendar(identifier: .gregorian)
        let seedValue = seed.utf8.reduce(0) { ($0 &* 33) &+ Int($1) }
        return (0..<13).map { offset in
            let monthsAgo = 12 - offset
            let date = calendar.date(byAdding: .month, value: -monthsAgo, to: now) ?? now
            let wave = ((seedValue &+ offset * 17) % 9) - 4
            let drift = (offset - 6) * 180
            let point = max(1_000, valueCents + (wave * 1_250) + drift)
            let resolved = offset == 12 ? valueCents : point
            return PricePoint(date: date, valueCents: resolved)
        }
    }
}
