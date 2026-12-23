import Foundation

/// A model family under a brand, such as Rolex Submariner or Omega Speedmaster.
struct WatchCatalogLine: Identifiable, Hashable {
    var id: String
    var brand: String
    var name: String
    var references: [SampleWatchReference]
    /// Bundled iconic watch used for the line card when a dedicated PNG exists.
    var artworkReference: SampleWatchReference?

    var referenceCountLabel: String {
        references.count == 1 ? "1 ref" : "\(references.count) refs"
    }

    var accessibilityIdentifier: String {
        "catalog-line-\(id)"
    }
}

/// Brand / line / reference catalog for the headerless Add flow.
/// The fourteen bundled collectible watches stay in `SampleWatchCatalog.all`.
/// Extra references reuse those PNGs when the line already has artwork.
enum WatchCatalog {
    static let extraReferences: [SampleWatchReference] = [
        extra("rolex-submariner-126610ln", "Rolex", "Submariner", "126610LN", 1_280_000, .submariner, "Calibre 3235", "41 mm"),
        extra("rolex-datejust-126300", "Rolex", "Datejust", "126300", 890_000, .generic, "Calibre 3235", "41 mm"),
        extra("rolex-datejust-126334", "Rolex", "Datejust", "126334", 1_150_000, .generic, "Calibre 3235", "41 mm"),
        extra("rolex-daytona-126500ln", "Rolex", "Daytona", "126500LN", 3_150_000, .generic, "Calibre 4131", "40 mm"),
        extra("rolex-gmt-master-ii-126710blnr", "Rolex", "GMT-Master II", "126710BLNR", 1_650_000, .generic, "Calibre 3285", "40 mm"),
        extra("omega-speedmaster-sapphire", "Omega", "Speedmaster Professional", "310.30.42.50.01.002", 710_000, .speedmaster, "Calibre 3861", "42 mm"),
        extra("omega-seamaster-300m", "Omega", "Seamaster Diver 300M", "210.30.42.20.01.001", 520_000, .generic, "Calibre 8800", "42 mm"),
        extra("omega-constellation-39", "Omega", "Constellation", "131.10.39.20.02.001", 610_000, .generic, "Calibre 8800", "39 mm"),
        extra("tudor-black-bay-79230n", "Tudor", "Black Bay", "79230N", 345_000, .blackBay, "MT5602", "41 mm"),
        extra("tudor-pelagos-25600tn", "Tudor", "Pelagos", "25600TN", 430_000, .generic, "MT5612", "42 mm"),
        extra("patek-nautilus-5711-014", "Patek Philippe", "Nautilus 5711/1A", "5711/1A-014", 11_800_000, .nautilus, "Calibre 26-330 S C", "40 mm"),
        extra("patek-aquanaut-5167a", "Patek Philippe", "Aquanaut", "5167A-001", 6_400_000, .generic, "Calibre 26-330 S C", "40 mm"),
        extra("patek-calatrava-5227g", "Patek Philippe", "Calatrava", "5227G-001", 3_900_000, .generic, "Calibre 26-330 S C", "39 mm"),
        extra("ap-royal-oak-15500-blue", "Audemars Piguet", "Royal Oak 15500ST", "15500ST.OO.1220ST.03", 4_050_000, .royalOak, "Calibre 4302", "41 mm"),
        extra("ap-royal-oak-offshore", "Audemars Piguet", "Royal Oak Offshore", "26470ST.OO.A027CA.01", 2_850_000, .generic, "Calibre 3126/3840", "42 mm"),
        extra("cartier-santos-large", "Cartier", "Santos Large", "WSSA0018", 780_000, .santos, "Calibre 1847 MC", "39.8 mm"),
        extra("cartier-tank-must", "Cartier", "Tank Must", "WSTA0041", 320_000, .generic, "Quartz", "33.7 mm"),
        extra("seiko-5-sports-srpd55", "Seiko", "5 Sports", "SRPD55K1", 27_500, .generic, "4R36", "42.5 mm"),
        extra("seiko-presage-srpb41", "Seiko", "Presage", "SRPB41J1", 42_000, .generic, "4R35", "40.5 mm"),
        extra("grand-seiko-heritage-sbgh273", "Grand Seiko", "Heritage", "SBGH273", 620_000, .generic, "Calibre 9S85", "40 mm"),
        extra("grand-seiko-evolution-9", "Grand Seiko", "Evolution 9", "SLGA009", 980_000, .generic, "Spring Drive 9RA2", "40 mm"),
        extra("breitling-navitimer-46", "Breitling", "Navitimer B01 Chronograph", "AB0137211B1A1", 820_000, .navitimer, "Breitling 01", "46 mm"),
        extra("breitling-superocean", "Breitling", "Superocean", "A17376211B1A1", 455_000, .generic, "Breitling 17", "42 mm"),
        extra("casio-gshock-gm2100", "Casio", "G-Shock GM-2100", "GM-2100-1A", 14_900, .gshock, "Carbon Core Guard", "44 mm"),
        extra("iwc-portugieser-automatic", "IWC", "Portugieser Automatic", "IW500705", 1_150_000, .portugieser, "Calibre 52010", "42.3 mm"),
        extra("jlc-reverso-tribute", "Jaeger-LeCoultre", "Reverso Tribute", "Q713842J", 980_000, .reverso, "Calibre 822", "27.4 mm"),
        extra("panerai-luminor-due", "Panerai", "Luminor Due", "PAM01274", 640_000, .luminor, "P.900", "42 mm"),
        extra("tag-heuer-carrera", "TAG Heuer", "Carrera", "CBS2210.FC6534", 575_000, .generic, "Calibre TH20-00", "39 mm")
    ]

    static var references: [SampleWatchReference] {
        SampleWatchCatalog.all + extraReferences
    }

    static func reference(id: String) -> SampleWatchReference? {
        references.first { $0.id == id }
    }

    /// Catalog brands in onboarding maker order, then any leftover catalog brands.
    static var brands: [String] {
        let catalogBrands = Set(references.map(\.brand))
        var ordered: [String] = []
        for maker in WatchmakerBrand.allCases {
            let name = catalogBrandName(for: maker)
            if catalogBrands.contains(name), !ordered.contains(name) {
                ordered.append(name)
            }
        }
        for brand in references.map(\.brand) where !ordered.contains(brand) {
            ordered.append(brand)
        }
        return ordered
    }

    static func lines(brand: String?) -> [WatchCatalogLine] {
        let scoped: [SampleWatchReference]
        if let brand, brand != allBrandsTitle {
            scoped = references.filter {
                $0.brand.compare(brand, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
        } else {
            scoped = references
        }

        var grouped: [String: [SampleWatchReference]] = [:]
        var order: [String] = []
        for sample in scoped {
            let key = lineID(brand: sample.brand, line: lineName(for: sample))
            if grouped[key] == nil {
                order.append(key)
                grouped[key] = []
            }
            grouped[key, default: []].append(sample)
        }

        return order.compactMap { key in
            guard let refs = grouped[key], let first = refs.first else { return nil }
            let artwork = refs.first { SampleWatchCatalog.reference(id: $0.id) != nil }
            return WatchCatalogLine(
                id: key,
                brand: first.brand,
                name: lineName(for: first),
                references: refs,
                artworkReference: artwork
            )
        }
    }

    static func line(id: String) -> WatchCatalogLine? {
        lines(brand: nil).first { $0.id == id }
    }

    /// All-tab catalog grouped in maker order.
    static func linesGroupedByBrand() -> [WatchCatalogBrandGroup] {
        brands.map { brand in
            WatchCatalogBrandGroup(brand: brand, lines: lines(brand: brand))
        }
        .filter { !$0.lines.isEmpty }
    }

    static func search(_ query: String) -> [SampleWatchReference] {
        WishlistAddFlow.filteredCatalog(query: query, catalog: references)
    }

    static func lineName(for sample: SampleWatchReference) -> String {
        lineNames[sample.id] ?? sample.model
    }

    static func lineID(brand: String, line: String) -> String {
        WatchArtworkAsset.normalizedSlug("\(brand)-\(line)")
    }

    /// Bundled `watch-<slug>` for a catalog reference, including extra refs that
    /// share a line with one of the fourteen iconic watches.
    static func bundledArtworkID(for sample: SampleWatchReference) -> String? {
        if SampleWatchCatalog.reference(id: sample.id) != nil {
            return sample.id
        }
        let line = lineName(for: sample)
        return SampleWatchCatalog.all.first {
            $0.brand == sample.brand && lineName(for: $0) == line
        }?.id
    }

    static let allBrandsTitle = "All"

    static func catalogBrandName(for maker: WatchmakerBrand) -> String {
        maker == .casioGShock ? "Casio" : maker.displayName
    }

    private static let lineNames: [String: String] = [
        SampleWatchCatalog.rolexSubmariner.id: "Submariner",
        SampleWatchCatalog.omegaSpeedmaster.id: "Speedmaster",
        SampleWatchCatalog.tudorBlackBay58.id: "Black Bay",
        SampleWatchCatalog.cartierSantos.id: "Santos",
        SampleWatchCatalog.seikoSKX.id: "SKX",
        SampleWatchCatalog.grandSeikoSnowflake.id: "Snowflake",
        SampleWatchCatalog.apRoyalOak.id: "Royal Oak",
        SampleWatchCatalog.breitlingNavitimer.id: "Navitimer",
        SampleWatchCatalog.casioGShock.id: "G-Shock",
        SampleWatchCatalog.iwcPortugieser.id: "Portugieser",
        SampleWatchCatalog.jlcReverso.id: "Reverso",
        SampleWatchCatalog.paneraiLuminor.id: "Luminor",
        SampleWatchCatalog.patekNautilus.id: "Nautilus",
        SampleWatchCatalog.tagHeuerMonaco.id: "Monaco",
        "rolex-submariner-126610ln": "Submariner",
        "rolex-datejust-126300": "Datejust",
        "rolex-datejust-126334": "Datejust",
        "rolex-daytona-126500ln": "Daytona",
        "rolex-gmt-master-ii-126710blnr": "GMT-Master II",
        "omega-speedmaster-sapphire": "Speedmaster",
        "omega-seamaster-300m": "Seamaster",
        "omega-constellation-39": "Constellation",
        "tudor-black-bay-79230n": "Black Bay",
        "tudor-pelagos-25600tn": "Pelagos",
        "patek-nautilus-5711-014": "Nautilus",
        "patek-aquanaut-5167a": "Aquanaut",
        "patek-calatrava-5227g": "Calatrava",
        "ap-royal-oak-15500-blue": "Royal Oak",
        "ap-royal-oak-offshore": "Royal Oak Offshore",
        "cartier-santos-large": "Santos",
        "cartier-tank-must": "Tank",
        "seiko-5-sports-srpd55": "5 Sports",
        "seiko-presage-srpb41": "Presage",
        "grand-seiko-heritage-sbgh273": "Heritage",
        "grand-seiko-evolution-9": "Evolution 9",
        "breitling-navitimer-46": "Navitimer",
        "breitling-superocean": "Superocean",
        "casio-gshock-gm2100": "G-Shock",
        "iwc-portugieser-automatic": "Portugieser",
        "jlc-reverso-tribute": "Reverso",
        "panerai-luminor-due": "Luminor",
        "tag-heuer-carrera": "Carrera"
    ]

    private static func extra(
        _ id: String,
        _ brand: String,
        _ model: String,
        _ reference: String,
        _ valueCents: Int,
        _ style: WatchArtworkStyle,
        _ movement: String,
        _ caseSize: String
    ) -> SampleWatchReference {
        SampleWatchReference(
            id: id,
            brand: brand,
            model: model,
            referenceNumber: reference,
            estimatedMarketValueCents: valueCents,
            artworkStyle: style,
            sampleConfidence: 0.90,
            photoConfidence: 0.78,
            movement: movement,
            caseSize: caseSize
        )
    }
}

// MARK: - Pass 5C Add Watch flow
/// Camera-first Add Watch stages. Search and catalog stay one tap away.
enum AddWatchStage: String, Equatable, CaseIterable {
    case camera
    case search
    case catalog
    case building
    case result
    case confirm
}

enum AddWatchFlow {
    static let initialStage: AddWatchStage = .camera
    /// Option 3 Halide HUD caption under the viewfinder reticle.
    static let cameraAlignCaption = "Align watch dial"
    /// Bottom mode rail labels. Camera stays selected on the capture stage.
    static let cameraModeTitles = ["Camera", "Search", "Browse", "Manual"]

    static func stageAfterOpeningSearch() -> AddWatchStage { .search }

    static func stageAfterOpeningCatalog() -> AddWatchStage { .catalog }

    static func stageAfterCapture() -> AddWatchStage { .building }

    static func stageAfterIdentification() -> AddWatchStage { .result }

    static func stageAfterResult() -> AddWatchStage { .confirm }

    static func returnsToCamera(from stage: AddWatchStage) -> Bool {
        stage == .search || stage == .catalog
    }

    /// Camera capture fills the screen. Later Add Watch stages keep the full card.
    static func usesFullScreenChrome(for stage: AddWatchStage) -> Bool {
        stage == .camera
    }
}

/// Groups catalog lines under a brand for the All tab.
struct WatchCatalogBrandGroup: Identifiable, Hashable {
    var brand: String
    var lines: [WatchCatalogLine]

    var id: String { brand }

    var accessibilityIdentifier: String {
        "catalog-brand-\(brand.replacingOccurrences(of: " ", with: "-"))"
    }
}

/// Shared scan / identify progression used by onboarding and Add Watch.
enum WatchScanIdentifyStep: Int, CaseIterable, Equatable {
    case analyzingImage = 0
    case identifyingWatch = 1
    case pullingLivePrices = 2

    var title: String {
        switch self {
        case .analyzingImage: return "Analyzing image"
        case .identifyingWatch: return "Identifying the watch"
        case .pullingLivePrices: return "Pulling live prices"
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .analyzingImage: return "scan-step-analyzing"
        case .identifyingWatch: return "scan-step-identifying"
        case .pullingLivePrices: return "scan-step-prices"
        }
    }
}

enum WatchScanIdentifyPhase: Equatable {
    case pending
    case active
    case done
}

enum WatchScanIdentifyProgress {
    static let steps = WatchScanIdentifyStep.allCases

    /// `completedCount` is the number of finished rows. The next unfinished
    /// row is active until every step is done.
    static func phase(for step: WatchScanIdentifyStep, completedCount: Int) -> WatchScanIdentifyPhase {
        let finished = max(0, min(completedCount, steps.count))
        if step.rawValue < finished { return .done }
        if step.rawValue == finished, finished < steps.count { return .active }
        return .pending
    }

    static func advancing(completedCount: Int) -> Int {
        min(max(completedCount, 0) + 1, steps.count)
    }

    static func isComplete(_ completedCount: Int) -> Bool {
        completedCount >= steps.count
    }
}

/// Slot-machine price roll-up. Values stay integer cents and never overshoot.
enum WatchScanOdometer {
    static let duration: TimeInterval = 0.65
    static let startCents = 0

    static func clampedTarget(_ cents: Int) -> Int {
        max(0, cents)
    }

    /// Ease-out cubic so the last digits settle instead of slamming.
    static func displayedCents(progress: Double, targetCents: Int, startCents: Int = startCents) -> Int {
        let target = clampedTarget(targetCents)
        let start = max(0, min(startCents, target))
        let t = min(max(progress, 0), 1)
        if t <= 0 { return start }
        if t >= 1 { return target }
        let eased = 1 - pow(1 - t, 3)
        let value = Double(start) + (Double(target - start) * eased)
        return min(target, max(start, Int(value.rounded())))
    }

    static func formattedUSD(cents: Int) -> String {
        CurrencyMath.formatUSD(cents: clampedTarget(cents))
    }
}

enum WatchScanAttributeKind: String, Equatable {
    case reference
    case movement
    case caseSize
    case year
    case dialMaterial
    case condition
}

struct WatchScanAttribute: Identifiable, Equatable {
    var kind: WatchScanAttributeKind
    var label: String
    var value: String
    var usesMono: Bool
    var symbolName: String

    var id: String { kind.rawValue }
}

struct WatchScanPriceTier: Identifiable, Equatable {
    var id: String
    var title: String
    var valueCents: Int
    var detail: String
}

struct WatchScanFacts: Equatable {
    var year: String
    var dialMaterial: String
    var condition: String
    var about: String
}

struct WatchScanResultModel: Equatable {
    var brand: String
    var model: String
    var referenceNumber: String
    var estimatedMarketValueCents: Int
    var historicalValues: [Int]
    var attributes: [WatchScanAttribute]
    var priceTiers: [WatchScanPriceTier]
    var about: String
    var artworkStyle: WatchArtworkStyle
    var catalogID: String?
    var sample: SampleWatchReference?

    var displayName: String {
        WatchNameFormatting.displayTitle(brand: brand, model: model)
    }
}

enum WatchScanCatalog {
    static func result(from sample: SampleWatchReference, confidence: Double? = nil) -> WatchScanResultModel {
        let identification = sample.identification(confidence: confidence ?? sample.sampleConfidence)
        return result(from: identification, sample: sample)
    }

    static func result(
        from identification: WatchIdentificationResult,
        sample: SampleWatchReference? = nil
    ) -> WatchScanResultModel {
        let resolvedSample = sample
            ?? identification.catalogID.flatMap { WatchCatalog.reference(id: $0) }
            ?? WatchCatalog.references.first {
                $0.brand == identification.brand
                    && $0.model == identification.model
                    && $0.referenceNumber == identification.referenceNumber
            }
        let facts = facts(for: resolvedSample, identification: identification)
        let series = identification.historicalSeries.map(\.valueCents)
        let values = series.isEmpty ? [identification.estimatedMarketValueCents] : series
        return WatchScanResultModel(
            brand: identification.brand,
            model: identification.model,
            referenceNumber: identification.referenceNumber,
            estimatedMarketValueCents: identification.estimatedMarketValueCents,
            historicalValues: values,
            attributes: attributes(
                reference: identification.referenceNumber,
                movement: resolvedSample?.movement ?? "Automatic",
                caseSize: resolvedSample?.caseSize ?? "—",
                facts: facts
            ),
            priceTiers: priceTiers(marketCents: identification.estimatedMarketValueCents),
            about: facts.about,
            artworkStyle: identification.artworkStyle,
            catalogID: identification.catalogID ?? resolvedSample?.id,
            sample: resolvedSample
        )
    }

    static func attributes(
        reference: String,
        movement: String,
        caseSize: String,
        facts: WatchScanFacts
    ) -> [WatchScanAttribute] {
        [
            WatchScanAttribute(kind: .reference, label: "Reference", value: reference, usesMono: true, symbolName: "number"),
            WatchScanAttribute(kind: .movement, label: "Movement", value: movement, usesMono: false, symbolName: "gearshape"),
            WatchScanAttribute(kind: .caseSize, label: "Case Size", value: caseSize, usesMono: true, symbolName: "ruler"),
            WatchScanAttribute(kind: .year, label: "Year", value: facts.year, usesMono: true, symbolName: "calendar"),
            WatchScanAttribute(kind: .dialMaterial, label: "Dial / Material", value: facts.dialMaterial, usesMono: false, symbolName: "paintpalette"),
            WatchScanAttribute(kind: .condition, label: "Condition / Full Set", value: facts.condition, usesMono: false, symbolName: "checkmark.seal")
        ]
    }

    static func priceTiers(marketCents: Int) -> [WatchScanPriceTier] {
        let market = max(0, marketCents)
        let fullSet = market
        let watchOnly = (market * 88) / 100
        let low = (market * 92) / 100
        let high = (market * 108) / 100
        return [
            WatchScanPriceTier(id: "full-set", title: "Full Set", valueCents: fullSet, detail: "Watch, box, and papers"),
            WatchScanPriceTier(id: "watch-only", title: "Watch Only", valueCents: watchOnly, detail: "Head only, no extras"),
            WatchScanPriceTier(
                id: "market-range",
                title: "Market Range",
                valueCents: market,
                detail: "\(CurrencyMath.formatUSD(cents: low)) – \(CurrencyMath.formatUSD(cents: high))"
            )
        ]
    }

    static func facts(
        for sample: SampleWatchReference?,
        identification: WatchIdentificationResult
    ) -> WatchScanFacts {
        if let sample, let known = knownFacts[sample.id] {
            return known
        }
        let name = identification.displayName
        return WatchScanFacts(
            year: "Current",
            dialMaterial: "Sample dial",
            condition: "Full set",
            about: "\(name) is a sample TimeBox match. Values stay labeled until a licensed price source is chosen."
        )
    }

    /// Collector notes for the fourteen bundled iconic watches.
    static let knownFacts: [String: WatchScanFacts] = [
        "rolex-submariner-124060": WatchScanFacts(
            year: "2020",
            dialMaterial: "Black / Oystersteel",
            condition: "Full set",
            about: "The no-date Submariner is the daily Rolex diver. Collectors watch 124060 for steel sports demand and a clean, unsigned dial."
        ),
        "omega-speedmaster-professional": WatchScanFacts(
            year: "2021",
            dialMaterial: "Black / Steel",
            condition: "Full set",
            about: "The Moonwatch stays liquid because the hesalite Professional is the reference most collectors mean when they say Speedmaster."
        ),
        "tudor-black-bay-58": WatchScanFacts(
            year: "2018",
            dialMaterial: "Black / Steel",
            condition: "Full set",
            about: "Black Bay 58 sits in the sweet spot of vintage 39 mm proportions and modern Tudor reliability."
        ),
        "cartier-santos-medium": WatchScanFacts(
            year: "2018",
            dialMaterial: "Silver / Steel",
            condition: "Full set",
            about: "Santos Medium is the wearable Cartier sports watch. Bracelet screws and a square case keep it distinct from round dress pieces."
        ),
        "seiko-skx007": WatchScanFacts(
            year: "1996",
            dialMaterial: "Black / Steel",
            condition: "Watch only",
            about: "SKX007 is the gateway diver. Unmodified examples with a tight bezel still trade as honest tool watches."
        ),
        "grand-seiko-snowflake": WatchScanFacts(
            year: "2010",
            dialMaterial: "White / Titanium",
            condition: "Full set",
            about: "Snowflake is the Grand Seiko many collectors start with: Spring Drive, Zaratsu polish, and a dial that reads like packed snow."
        ),
        "ap-royal-oak-15500": WatchScanFacts(
            year: "2019",
            dialMaterial: "Blue / Steel",
            condition: "Full set",
            about: "15500ST replaced the 15400 with a cleaner dial and in-house 4302. Steel Royal Oaks still set the sports-luxury ceiling."
        ),
        "breitling-navitimer": WatchScanFacts(
            year: "2022",
            dialMaterial: "Black / Steel",
            condition: "Full set",
            about: "Navitimer B01 keeps the slide-rule bezel that pilots actually used. Collectors buy it for the chronograph, not a quiet dress watch."
        ),
        "casio-gshock-oak": WatchScanFacts(
            year: "2019",
            dialMaterial: "Black / Resin",
            condition: "Full set",
            about: "GA-2100 is the CasiOak: octagonal, thin for a G-Shock, and still a beater that collectors actually wear."
        ),
        "iwc-portugieser": WatchScanFacts(
            year: "2020",
            dialMaterial: "Blue / Steel",
            condition: "Full set",
            about: "Portugieser Chronograph is IWC's dress-sport staple. Leaf hands and a railroad minute track do most of the talking."
        ),
        "jlc-reverso-classic": WatchScanFacts(
            year: "2016",
            dialMaterial: "Silver / Steel",
            condition: "Full set",
            about: "Reverso Classic keeps the reversible Art Deco case Jaeger-LeCoultre built for polo. The silver dial and black strap are the classic pairing."
        ),
        "panerai-luminor-marina": WatchScanFacts(
            year: "2020",
            dialMaterial: "Black / Steel",
            condition: "Full set",
            about: "Luminor Marina is the sandwich-dial Panerai most people picture: crown guard, cushion case, and a huge lume plot."
        ),
        "patek-nautilus-5711": WatchScanFacts(
            year: "2006",
            dialMaterial: "Blue / Steel",
            condition: "Full set",
            about: "5711/1A is the steel Nautilus collectors still treat as a grail. Sample values stay labeled until a licensed source exists."
        ),
        "tag-heuer-monaco": WatchScanFacts(
            year: "2015",
            dialMaterial: "Blue / Steel",
            condition: "Full set",
            about: "Monaco Calibre 11 is the square Heuer. Left-hand crown and racing provenance keep it separate from round Carreras."
        )
    ]
}
