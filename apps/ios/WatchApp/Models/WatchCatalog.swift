import Foundation
import os

/// Brand and reference catalog for Add Watch search and Wishlist discovery.
/// The fourteen bundled collectible watches stay in `SampleWatchCatalog.all`.
/// Extra references have their own PNG or reuse one from the same line.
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

    /// The built-in watches, then every model the server added. Use it to browse, search and look up.
    static var listed: [SampleWatchReference] { listing.withLock(\.watches) }

    /// Replaces the server's models. An empty list leaves the built-in watches.
    static func setServerWatches(_ watches: [SampleWatchReference]) {
        let next = Listing(server: watches)
        listing.withLock { $0 = next }
    }

    private static let listing = OSAllocatedUnfairLock(initialState: Listing(server: []))

    /// Built once per change, because views read it on every render.
    private struct Listing {
        let watches: [SampleWatchReference]
        let brands: [String]
        let byID: [String: SampleWatchReference]
        let serverByName: [String: SampleWatchReference]

        init(server: [SampleWatchReference]) {
            watches = WatchCatalog.references + server
            brands = WatchCatalog.orderedBrands(watches)
            byID = Dictionary(watches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            serverByName = Dictionary(
                server.map { (WatchCatalog.nameKey($0.brand, $0.model), $0) }, uniquingKeysWith: { first, _ in first }
            )
        }
    }

    private static func nameKey(_ brand: String, _ model: String) -> String {
        "\(brand)|\(model)".folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    static func reference(id: String) -> SampleWatchReference? {
        listing.withLock { $0.byID[id] }
    }

    /// The listed watch with this name. A server model has no reference, so a typed one does not rule it out.
    static func listed(brand: String?, model: String?, reference: String?) -> SampleWatchReference? {
        references.first { WishlistDiscovery.matches(brand: brand, model: model, reference: reference, sample: $0) }
            ?? listing.withLock { $0.serverByName[nameKey(brand ?? "", model ?? "")] }
    }

    static func hasPicture(_ sample: SampleWatchReference) -> Bool {
        sample.picture != nil || bundledArtworkID(for: sample) != nil
    }

    /// Brands in onboarding maker order, then the rest by name.
    static var brands: [String] { listing.withLock(\.brands) }

    private static func orderedBrands(_ watches: [SampleWatchReference]) -> [String] {
        let catalogBrands = Set(watches.map(\.brand))
        var ordered: [String] = []
        for maker in WatchmakerBrand.allCases {
            let name = catalogBrandName(for: maker)
            if catalogBrands.contains(name), !ordered.contains(name) {
                ordered.append(name)
            }
        }
        return ordered + catalogBrands.subtracting(ordered).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func search(_ query: String) -> [SampleWatchReference] {
        WishlistDiscovery.filtered(listed, query: query)
    }

    static func lineName(for sample: SampleWatchReference) -> String {
        lineNames[sample.id] ?? sample.model
    }

    /// The cutout for a watch someone owns: its own, or one that looks the same.
    static func exactArtworkID(for sample: SampleWatchReference) -> String? {
        if renderedReferences.contains(where: { $0.id == sample.id }) { return sample.id }
        return sameLook[sample.id]
    }

    /// Same dial, metal, bezel and strap. Only size or a date window differs.
    private static let sameLook = [
        "rolex-submariner-126610ln": "rolex-submariner-124060",
        "omega-speedmaster-sapphire": "omega-speedmaster-professional",
        "cartier-santos-large": "cartier-santos-medium"
    ]

    /// Cutout for a catalog listing. It may borrow one from the same line, so never use it for an owned watch.
    /// A server model never borrows one, because a shared line name can hide a different watch.
    static func bundledArtworkID(for sample: SampleWatchReference) -> String? {
        guard sample.isBuiltIn else { return nil }
        if renderedReferences.contains(where: { $0.id == sample.id }) {
            return sample.id
        }
        let line = lineName(for: sample)
        return renderedReferences.first {
            $0.brand == sample.brand && lineName(for: $0) == line
        }?.id
    }

    /// Every reference with its own `watch-<id>` image, the fourteen iconic watches first.
    static let renderedReferences: [SampleWatchReference] = SampleWatchCatalog.all + extraReferences.filter {
        renderedExtraIDs.contains($0.id)
    }

    private static let renderedExtraIDs: Set<String> = [
        "rolex-daytona-126500ln", "rolex-datejust-126334", "rolex-gmt-master-ii-126710blnr",
        "omega-seamaster-300m", "omega-constellation-39", "tudor-pelagos-25600tn",
        "patek-aquanaut-5167a", "patek-calatrava-5227g", "ap-royal-oak-offshore", "cartier-tank-must",
        "seiko-5-sports-srpd55", "grand-seiko-heritage-sbgh273", "breitling-superocean", "tag-heuer-carrera"
    ]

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

// MARK: - Add Watch flow
/// Source menu first (take a photo, choose from gallery, paste a link, or search catalog).
enum AddWatchStage: String, Equatable, CaseIterable {
    case camera
    case caseback
    case url
    case adjustment
    case search
    case building
    /// The photo needs a retake, or the scan has no answer.
    case prompt
    case question
    case choose
    case result
    case pricing
    case confirm
    case saved
}

enum AddWatchFlow {
    static let initialStage: AddWatchStage = .camera
    /// Option 3 Halide HUD caption under the viewfinder reticle.
    static let cameraAlignCaption = "Center the dial"

    static func stageAfterOpeningSearch() -> AddWatchStage { .search }

    static func stageAfterCapture() -> AddWatchStage { .building }

    static func stageAfterIdentification() -> AddWatchStage { .result }

    static func stageAfterResult() -> AddWatchStage { .confirm }

    static func stageAfterSave() -> AddWatchStage { .saved }

    static func popupStyle(for stage: AddWatchStage) -> CustomPopupStyle {
        switch stage {
        case .url:
            return .tray
        case .search:
            return .fullCard
        default:
            return .fullScreen
        }
    }

    static func usesFullScreenChrome(for stage: AddWatchStage) -> Bool {
        popupStyle(for: stage) == .fullScreen
    }
}

enum WatchScanAttributeKind: String, Equatable {
    case reference
    case movement
    case caseSize
    case year
    case dialMaterial
    case bezel
    case strap
}

struct WatchScanAttribute: Identifiable, Equatable {
    var kind: WatchScanAttributeKind
    var label: String
    var value: String

    var id: String { kind.rawValue }
}

struct WatchScanFacts: Equatable {
    var year: String
    var dialMaterial: String
}

struct WatchScanResultModel: Equatable {
    var brand: String
    var model: String
    var referenceNumber: String
    /// `nil` when no price is known.
    var estimatedMarketValueCents: Int?
    var attributes: [WatchScanAttribute]
    var sample: SampleWatchReference?
    /// Set when the answer came from a photo.
    var scan: ScanDetails? = nil

    var displayName: String {
        WatchNameFormatting.displayTitle(brand: brand, model: model)
    }

    /// A scan brings its own range. A catalog pick has a placeholder spread of 8% either side.
    /// A server model has one price and no range.
    var lowCents: Int? { scan == nil ? wholeDollars(percent: 92) : scan?.lowCents }
    var highCents: Int? { scan == nil ? wholeDollars(percent: 108) : scan?.highCents }

    private func wholeDollars(percent: Int) -> Int? {
        guard sample?.isBuiltIn != false else { return nil }
        return estimatedMarketValueCents.map { (max(0, $0) * percent / 10_000) * 100 }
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
        if let scan = identification.scan { return result(from: identification, scan: scan) }
        let resolvedSample = sample
            ?? identification.catalogID.flatMap { WatchCatalog.reference(id: $0) }
            ?? WatchCatalog.references.first {
                $0.brand == identification.brand
                    && $0.model == identification.model
                    && $0.referenceNumber == identification.referenceNumber
            }
        // The server knows a model's name, not its movement, size or year.
        let isBuiltIn = resolvedSample?.isBuiltIn != false
        let facts = facts(for: resolvedSample)
        return WatchScanResultModel(
            brand: identification.brand,
            model: identification.model,
            referenceNumber: identification.referenceNumber,
            estimatedMarketValueCents: identification.estimatedMarketValueCents,
            attributes: !isBuiltIn ? [] : attributes(
                reference: identification.referenceNumber,
                movement: resolvedSample?.movement ?? "Automatic",
                caseSize: resolvedSample?.caseSize ?? "—",
                facts: facts
            ),
            sample: resolvedSample
        )
    }

    /// Facts come only from what the photo shows. The catalog's movement or year could belong to another version.
    private static func result(from identification: WatchIdentificationResult, scan: ScanDetails) -> WatchScanResultModel {
        let traits: [(WatchScanAttributeKind, String, String)] = [
            (.dialMaterial, "Dial", scan.traits.dialColor),
            (.caseSize, "Case", scan.traits.caseMaterial),
            (.bezel, "Bezel", scan.traits.bezelType),
            (.strap, "Strap", scan.traits.strapType == "metal_bracelet" ? "metal" : scan.traits.strapType)
        ]
        return WatchScanResultModel(
            brand: identification.brand,
            model: identification.model,
            referenceNumber: identification.referenceNumber,
            estimatedMarketValueCents: identification.estimatedMarketValueCents,
            attributes: traits.compactMap { kind, label, raw in
                ScanTraits.label(raw).map { WatchScanAttribute(kind: kind, label: label, value: $0) }
            },
            sample: nil,
            scan: scan
        )
    }

    static func attributes(
        reference: String,
        movement: String,
        caseSize: String,
        facts: WatchScanFacts
    ) -> [WatchScanAttribute] {
        [
            WatchScanAttribute(kind: .reference, label: "Reference", value: reference),
            WatchScanAttribute(kind: .movement, label: "Movement", value: movement),
            WatchScanAttribute(kind: .caseSize, label: "Case", value: caseSize),
            WatchScanAttribute(kind: .year, label: "Year", value: facts.year),
            WatchScanAttribute(kind: .dialMaterial, label: "Dial / Material", value: facts.dialMaterial)
        ]
    }

    static func facts(for sample: SampleWatchReference?) -> WatchScanFacts {
        if let sample, let known = knownFacts[sample.id] {
            return known
        }
        return WatchScanFacts(
            year: "Current",
            dialMaterial: "—"
        )
    }

    /// Year and dial for the fourteen bundled iconic watches.
    static let knownFacts: [String: WatchScanFacts] = [
        "rolex-submariner-124060": WatchScanFacts(
            year: "2020",
            dialMaterial: "Black / Oystersteel"
        ),
        "omega-speedmaster-professional": WatchScanFacts(
            year: "2021",
            dialMaterial: "Black / Steel"
        ),
        "tudor-black-bay-58": WatchScanFacts(
            year: "2018",
            dialMaterial: "Black / Steel"
        ),
        "cartier-santos-medium": WatchScanFacts(
            year: "2018",
            dialMaterial: "Silver / Steel"
        ),
        "seiko-skx007": WatchScanFacts(
            year: "1996",
            dialMaterial: "Black / Steel"
        ),
        "grand-seiko-snowflake": WatchScanFacts(
            year: "2010",
            dialMaterial: "White / Titanium"
        ),
        "ap-royal-oak-15500": WatchScanFacts(
            year: "2019",
            dialMaterial: "Blue / Steel"
        ),
        "breitling-navitimer": WatchScanFacts(
            year: "2022",
            dialMaterial: "Black / Steel"
        ),
        "casio-gshock-oak": WatchScanFacts(
            year: "2019",
            dialMaterial: "Black / Resin"
        ),
        "iwc-portugieser": WatchScanFacts(
            year: "2020",
            dialMaterial: "Blue / Steel"
        ),
        "jlc-reverso": WatchScanFacts(
            year: "2016",
            dialMaterial: "Silver / Steel"
        ),
        "panerai-luminor": WatchScanFacts(
            year: "2020",
            dialMaterial: "Black / Steel"
        ),
        "patek-nautilus-5711": WatchScanFacts(
            year: "2006",
            dialMaterial: "Blue / Steel"
        ),
        "tag-heuer-monaco": WatchScanFacts(
            year: "2015",
            dialMaterial: "Blue / Steel"
        )
    ]
}
