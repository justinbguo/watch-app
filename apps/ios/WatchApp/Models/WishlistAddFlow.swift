import Foundation

/// Two-step wishlist add: catalog picker, then target price and notes.
enum WishlistAddFlow {
    enum Step: Equatable {
        case catalog
        case catalogDetails
        case custom
        case edit
    }

    static func filteredCatalog(
        query: String,
        catalog: [SampleWatchReference] = WatchCatalog.references
    ) -> [SampleWatchReference] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return catalog }
        return catalog.filter { sample in
            [sample.brand, sample.model, sample.referenceNumber, sample.displayName]
                .contains { $0.localizedCaseInsensitiveContains(trimmed) }
        }
    }

    static func draft(
        from sample: SampleWatchReference,
        targetPrice: String,
        notes: String
    ) -> WishlistDraft {
        WishlistDraft(
            brand: sample.brand,
            model: sample.model,
            reference: sample.referenceNumber,
            estimatedPriceCents: CurrencyMath.cents(fromDollarString: targetPrice)
                ?? sample.estimatedMarketValueCents,
            notes: trimmedNotes(notes),
            artworkStyle: sample.artworkStyle,
            catalogID: sample.id
        )
    }

    static func customDraft(
        brand: String,
        model: String,
        reference: String,
        targetPrice: String,
        notes: String,
        artworkStyle: WatchArtworkStyle = .generic
    ) -> WishlistDraft? {
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBrand.isEmpty, !trimmedModel.isEmpty else { return nil }
        return WishlistDraft(
            brand: trimmedBrand,
            model: trimmedModel,
            reference: reference.trimmingCharacters(in: .whitespacesAndNewlines),
            estimatedPriceCents: CurrencyMath.cents(fromDollarString: targetPrice),
            notes: trimmedNotes(notes),
            artworkStyle: artworkStyle,
            catalogID: nil
        )
    }

    static func trimmedNotes(_ notes: String) -> String? {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Catalog pick stays in the same sheet. Nested sheets swallow the row tap.
    static func stepAfterSelectingCatalogSample() -> Step { .catalogDetails }

    static func stepAfterChoosingCustom() -> Step { .custom }

    static func stepAfterLeavingDetails() -> Step { .catalog }

    static func showsCatalogPicker(for step: Step, isEditing: Bool) -> Bool {
        !isEditing && step == .catalog
    }

    static func showsIdentityFields(for step: Step, isEditing: Bool) -> Bool {
        isEditing || step == .custom
    }
}
