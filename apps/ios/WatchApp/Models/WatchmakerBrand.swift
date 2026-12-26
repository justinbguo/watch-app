import Foundation

/// Watchmakers with a bundled logo.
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

    /// Makers with at least one catalog watch, so every onboarding tile leads to a value.
    static let withCatalogWatches = allCases.filter { !$0.catalogWatches.isEmpty }

    var catalogWatches: [SampleWatchReference] {
        let name = WatchCatalog.catalogBrandName(for: self)
        return WatchCatalog.references.filter { $0.brand == name }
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
}
