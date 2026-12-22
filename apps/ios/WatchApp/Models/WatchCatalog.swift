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
    case confirm
}

enum AddWatchFlow {
    static let initialStage: AddWatchStage = .camera

    static func stageAfterOpeningSearch() -> AddWatchStage { .search }

    static func stageAfterOpeningCatalog() -> AddWatchStage { .catalog }

    static func stageAfterCapture() -> AddWatchStage { .building }

    static func stageAfterIdentification() -> AddWatchStage { .confirm }

    static func returnsToCamera(from stage: AddWatchStage) -> Bool {
        stage == .search || stage == .catalog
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
