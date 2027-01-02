import Foundation

/// Browseable Wishlist discovery: For you recommendations, brand tabs, and saved matching.
enum WishlistDiscovery {
    static let recommendedCount = 10
    static let favoriteBrandQuota = 4
    static let forYouTab = "For you"
    static let savedTab = "Saved"
    static let allTab = WatchCatalog.allBrandsTitle

    /// Horizontal discovery tabs. `Saved` appears only after the collector saves a watch.
    static func tabs(savedCount: Int) -> [String] {
        var tabs: [String] = []
        if savedCount > 0 {
            tabs.append(savedTab)
        }
        tabs.append(forYouTab)
        tabs.append(allTab)
        tabs.append(contentsOf: WatchCatalog.brands)
        return tabs
    }

    static func defaultTab(savedCount: Int) -> String {
        _ = savedCount
        return forYouTab
    }

    static func tabTitle(_ tab: String, savedCount: Int) -> String {
        if tab == savedTab {
            return "Saved (\(savedCount))"
        }
        return tab
    }

    /// Brand-filtered tabs already name the maker, so cards show the model only.
    static func omitsBrandPrefix(for tab: String) -> Bool {
        WatchCatalog.brands.contains(tab)
    }

    static func tabAccessibilityID(_ tab: String) -> String {
        let slug = tab
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        return "wishlist-tab-\(slug)"
    }

    /// Maps an onboarding favorite-brand label onto a catalog brand name.
    static func catalogBrand(forFavorite favorite: String?) -> String? {
        let trimmed = favorite?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { return nil }

        if let maker = WatchmakerBrand.allCases.first(where: {
            $0.displayName.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }) {
            let catalogName = WatchCatalog.catalogBrandName(for: maker)
            return WatchCatalog.brands.contains(catalogName) ? catalogName : nil
        }

        return WatchCatalog.brands.first {
            $0.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    /// Exactly ten unique catalog watches. Favorite-brand pieces come first, then iconic collector watches.
    static func recommended(
        favoriteBrand: String?,
        catalog: [SampleWatchReference] = WatchCatalog.references,
        iconic: [SampleWatchReference] = SampleWatchCatalog.all
    ) -> [SampleWatchReference] {
        var result: [SampleWatchReference] = []
        var seen = Set<String>()

        func append(_ samples: [SampleWatchReference], limit: Int = recommendedCount) {
            for sample in samples where result.count < limit {
                if seen.insert(sample.id).inserted {
                    result.append(sample)
                }
            }
        }

        if let brand = catalogBrand(forFavorite: favoriteBrand) {
            let brandWatches = catalog.filter {
                $0.brand.compare(brand, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
            let iconicIDs = Set(iconic.map(\.id))
            let iconicBrand = brandWatches.filter { iconicIDs.contains($0.id) }
            let extraBrand = brandWatches.filter { !iconicIDs.contains($0.id) }
            append(iconicBrand + extraBrand, limit: min(favoriteBrandQuota, recommendedCount))
        }

        append(iconic)
        append(catalog)
        return Array(result.prefix(recommendedCount))
    }

    static func watches(
        for tab: String,
        favoriteBrand: String?,
        query: String = "",
        catalog: [SampleWatchReference] = WatchCatalog.listed
    ) -> [SampleWatchReference] {
        let scoped: [SampleWatchReference]
        switch tab {
        case forYouTab:
            scoped = recommended(favoriteBrand: favoriteBrand, catalog: catalog.filter(\.isBuiltIn))
        case allTab:
            // Hundreds of server models have no picture yet. Their brand tab and search still list them.
            scoped = catalog.filter(WatchCatalog.hasPicture)
        case savedTab:
            scoped = catalog
        default:
            scoped = catalog.filter {
                $0.brand.compare(tab, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
        }
        return filtered(scoped, query: query)
    }

    static func groupedByBrand(
        _ watches: [SampleWatchReference]
    ) -> [(brand: String, watches: [SampleWatchReference])] {
        WatchCatalog.brands.compactMap { brand in
            let matches = watches.filter {
                $0.brand.compare(brand, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
            return matches.isEmpty ? nil : (brand, matches)
        }
    }

    static func filtered(
        _ watches: [SampleWatchReference],
        query: String
    ) -> [SampleWatchReference] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return watches }
        return watches.filter { sample in
            [sample.brand, sample.model, sample.referenceNumber, sample.displayName]
                .contains { $0.localizedCaseInsensitiveContains(trimmed) }
        }
    }

    static func savedItem(
        matching sample: SampleWatchReference,
        in wishlist: [WishlistItem]
    ) -> WishlistItem? {
        wishlist.first { item in
            matches(item, sample: sample)
        }
    }

    static func matches(_ item: WishlistItem, sample: SampleWatchReference) -> Bool {
        matches(brand: item.brand, model: item.model, reference: item.reference, sample: sample)
    }

    static func matches(brand: String?, model: String?, reference: String?, sample: SampleWatchReference) -> Bool {
        let brandMatch = (brand ?? "").compare(
            sample.brand,
            options: [.caseInsensitive, .diacriticInsensitive]
        ) == .orderedSame
        let modelMatch = (model ?? "").compare(
            sample.model,
            options: [.caseInsensitive, .diacriticInsensitive]
        ) == .orderedSame
        let itemReference = (reference ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // A server model has no reference, so any version of it matches.
        let referenceMatch = itemReference.isEmpty || sample.referenceNumber.isEmpty
            || itemReference.compare(
                sample.referenceNumber,
                options: [.caseInsensitive, .diacriticInsensitive]
            ) == .orderedSame
        return brandMatch && modelMatch && referenceMatch
    }

    static func catalogSample(for item: WishlistItem) -> SampleWatchReference? {
        WatchCatalog.listed(brand: item.brand, model: item.model, reference: item.reference)
    }
}
