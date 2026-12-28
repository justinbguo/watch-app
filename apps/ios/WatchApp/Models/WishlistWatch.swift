import Foundation

/// A watch on the Wishlist tab, saved or not. Joins the catalog entry to the collector's saved item.
struct WishlistWatch: Hashable {
    let brand: String
    let model: String
    let reference: String
    let artworkStyle: WatchArtworkStyle
    /// `nil` for watches outside the catalog. Those have no market value or history.
    let sample: SampleWatchReference?
    /// Opens the page with the target price field active.
    var focusesTarget = false
    private let itemID: UUID?

    init(sample: SampleWatchReference) {
        brand = sample.brand
        model = sample.model
        reference = sample.referenceNumber
        artworkStyle = sample.artworkStyle
        self.sample = sample
        itemID = nil
    }

    init(item: WishlistItem) {
        brand = item.brand ?? ""
        model = item.model ?? ""
        reference = item.reference ?? ""
        artworkStyle = item.artworkStyle
        sample = WishlistDiscovery.catalogSample(for: item)
        itemID = item.id
    }

    init(collectorWatch watch: CollectorWatch) {
        brand = watch.brand ?? ""
        model = watch.model ?? ""
        reference = watch.reference ?? ""
        artworkStyle = watch.artworkStyle
        sample = WatchCatalog.references.first {
            WishlistDiscovery.matches(brand: watch.brand, model: watch.model, reference: watch.reference, sample: $0)
        }
        itemID = nil
    }

    var marketValueCents: Int? {
        MarketPricingCache.marketValueCents(
            catalogID: sample?.id,
            reference: reference,
            fallback: sample?.estimatedMarketValueCents
        )
    }

    func savedItem(in wishlist: [WishlistItem]) -> WishlistItem? {
        if let itemID, let item = wishlist.first(where: { $0.id == itemID }) {
            return item
        }
        if let sample {
            return WishlistDiscovery.savedItem(matching: sample, in: wishlist)
        }
        // A custom watch gets a new ID when it is removed and saved again.
        return wishlist.first {
            ($0.brand ?? "") == brand && ($0.model ?? "") == model && ($0.reference ?? "") == reference
        }
    }

    func draft(targetCents: Int?, notes: String?) -> WishlistDraft {
        WishlistDraft(
            brand: brand,
            model: model,
            reference: reference,
            estimatedPriceCents: targetCents,
            notes: WishlistForm.trimmedNotes(notes ?? ""),
            artworkStyle: artworkStyle,
            catalogID: sample?.id
        )
    }

    /// One-tap save. The target starts at market value until the collector sets one.
    var quickSaveDraft: WishlistDraft {
        draft(targetCents: marketValueCents, notes: nil)
    }
}

/// Editable Wishlist fields: target price and notes.
struct WishlistForm: Equatable {
    var targetPrice: String
    var notes: String

    init(item: WishlistItem?, marketValueCents: Int?) {
        let target = item == nil ? marketValueCents : item?.estimatedPriceCents
        targetPrice = target.map(CurrencyMath.fieldText(cents:)) ?? ""
        notes = item?.notes ?? ""
    }

    var targetCents: Int? {
        CurrencyMath.cents(fromDollarString: targetPrice)
    }

    /// Empty is valid and means no target. Text that is not a price is not.
    var hasValidTarget: Bool {
        if targetPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return (targetCents ?? -1) >= 0
    }

    func differs(from item: WishlistItem) -> Bool {
        !hasValidTarget
            || targetCents != item.estimatedPriceCents
            || Self.trimmedNotes(notes) != Self.trimmedNotes(item.notes ?? "")
    }

    func applied(to item: WishlistItem) -> WishlistItem {
        var updated = item
        updated.estimatedPriceCents = targetCents
        updated.notes = Self.trimmedNotes(notes)
        return updated
    }

    /// Always returns a line, so the form keeps its height while the target changes.
    func targetCaption(marketValueCents: Int?) -> String {
        guard hasValidTarget else { return "Enter a price such as 9500." }
        guard let targetCents else { return "Set the price you want to pay." }
        guard let marketValueCents else { return "No market value for this watch yet." }
        let gap = targetCents - marketValueCents
        if gap == 0 { return "Same as market value." }
        return "\(CurrencyMath.formatUSD(cents: abs(gap))) \(gap < 0 ? "below" : "above") market value."
    }

    static func trimmedNotes(_ notes: String) -> String? {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
