import Foundation

/// Eighteen favorite-brand choices for onboarding, plus the bundled demo watch
/// used by the mock scanner.
enum WatchmakerBrand: String, CaseIterable, Hashable, Identifiable {
    case rolex
    case omega
    case patekPhilippe
    case audemarsPiguet
    case cartier
    case tudor
    case seiko
    case grandSeiko
    case jaegerLeCoultre
    case iwc
    case breitling
    case tagHeuer
    case panerai
    case aLangeSoehne
    case vacheronConstantin
    case tissot
    case hamilton
    case casioGShock

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rolex: return "Rolex"
        case .omega: return "Omega"
        case .patekPhilippe: return "Patek Philippe"
        case .audemarsPiguet: return "Audemars Piguet"
        case .cartier: return "Cartier"
        case .tudor: return "Tudor"
        case .seiko: return "Seiko"
        case .grandSeiko: return "Grand Seiko"
        case .jaegerLeCoultre: return "Jaeger-LeCoultre"
        case .iwc: return "IWC"
        case .breitling: return "Breitling"
        case .tagHeuer: return "TAG Heuer"
        case .panerai: return "Panerai"
        case .aLangeSoehne: return "A. Lange & Söhne"
        case .vacheronConstantin: return "Vacheron Constantin"
        case .tissot: return "Tissot"
        case .hamilton: return "Hamilton"
        case .casioGShock: return "Casio / G-Shock"
        }
    }

    var logoAssetName: String {
        switch self {
        case .rolex: return "brand-rolex"
        case .omega: return "brand-omega"
        case .patekPhilippe: return "brand-patek-philippe"
        case .audemarsPiguet: return "brand-audemars-piguet"
        case .cartier: return "brand-cartier"
        case .tudor: return "brand-tudor"
        case .seiko: return "brand-seiko"
        case .grandSeiko: return "brand-grand-seiko"
        case .jaegerLeCoultre: return "brand-jaeger-lecoultre"
        case .iwc: return "brand-iwc"
        case .breitling: return "brand-breitling"
        case .tagHeuer: return "brand-tag-heuer"
        case .panerai: return "brand-panerai"
        case .aLangeSoehne: return "brand-a-lange-soehne"
        case .vacheronConstantin: return "brand-vacheron-constantin"
        case .tissot: return "brand-tissot"
        case .hamilton: return "brand-hamilton"
        case .casioGShock: return "brand-g-shock"
        }
    }

    /// Bundled iconic watch for the mock scan. Brands without a dedicated
    /// render fall back to the Rolex Submariner 124060.
    var demoWatchID: String {
        switch self {
        case .rolex, .aLangeSoehne, .vacheronConstantin, .tissot, .hamilton:
            return SampleWatchCatalog.rolexSubmariner.id
        case .omega:
            return SampleWatchCatalog.omegaSpeedmaster.id
        case .patekPhilippe:
            return SampleWatchCatalog.patekNautilus.id
        case .audemarsPiguet:
            return SampleWatchCatalog.apRoyalOak.id
        case .cartier:
            return SampleWatchCatalog.cartierSantos.id
        case .tudor:
            return SampleWatchCatalog.tudorBlackBay58.id
        case .seiko:
            return SampleWatchCatalog.seikoSKX.id
        case .grandSeiko:
            return SampleWatchCatalog.grandSeikoSnowflake.id
        case .jaegerLeCoultre:
            return SampleWatchCatalog.jlcReverso.id
        case .iwc:
            return SampleWatchCatalog.iwcPortugieser.id
        case .breitling:
            return SampleWatchCatalog.breitlingNavitimer.id
        case .tagHeuer:
            return SampleWatchCatalog.tagHeuerMonaco.id
        case .panerai:
            return SampleWatchCatalog.paneraiLuminor.id
        case .casioGShock:
            return SampleWatchCatalog.casioGShock.id
        }
    }

    var demoWatch: SampleWatchReference {
        SampleWatchCatalog.reference(id: demoWatchID) ?? SampleWatchCatalog.rolexSubmariner
    }

    static func named(_ value: String?) -> WatchmakerBrand? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return allCases.first {
            $0.displayName.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    /// Catalog watches say `Casio`, while onboarding lists `Casio / G-Shock`.
    static func logoAssetName(forWatchBrand value: String?) -> String? {
        if let brand = named(value) { return brand.logoAssetName }
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed == "casio" || trimmed == "g-shock" ? casioGShock.logoAssetName : nil
    }

    static func demoWatch(forFavoriteBrand name: String?) -> SampleWatchReference {
        named(name)?.demoWatch ?? SampleWatchCatalog.rolexSubmariner
    }
}
