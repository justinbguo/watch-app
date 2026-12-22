import Foundation

/// Display helpers for watch brand and model lines.
enum WatchNameFormatting {
    /// Brand line for collection and wishlist rows. Never returns an empty
    /// string when a catalog brand can be inferred from the model.
    static func displayBrand(brand: String?, model: String?) -> String {
        let trimmedBrand = (brand ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedBrand.isEmpty {
            return trimmedBrand
        }

        let trimmedModel = (model ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedModel.isEmpty else { return "" }

        for sample in SampleWatchCatalog.all {
            if trimmedModel.compare(sample.brand, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                || trimmedModel.lowercased().hasPrefix(sample.brand.lowercased() + " ")
                || trimmedModel.compare(sample.model, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame {
                return sample.brand
            }
        }
        return ""
    }

    /// Model line for a two-line brand / model stack.
    /// When `model` already starts with `brand`, the brand prefix is removed
    /// so Collection can show "Tudor" above "Black Bay 58".
    static func displayModel(brand: String?, model: String?) -> String {
        let trimmedModel = (model ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = displayBrand(brand: brand, model: model)

        if trimmedModel.isEmpty {
            return trimmedBrand.isEmpty ? "Untitled watch" : trimmedBrand
        }
        guard !trimmedBrand.isEmpty else { return trimmedModel }

        if trimmedModel.compare(trimmedBrand, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame {
            return trimmedModel
        }

        let prefix = trimmedBrand + " "
        if trimmedModel.lowercased().hasPrefix(prefix.lowercased()) {
            let remainder = String(trimmedModel.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return remainder.isEmpty ? trimmedModel : remainder
        }
        return trimmedModel
    }

    /// Wishlist discovery title. Brand tabs omit the redundant maker prefix.
    static func discoveryCardTitle(brand: String?, model: String?, omitBrand: Bool) -> String {
        if omitBrand {
            return displayModel(brand: brand, model: model)
        }
        return displayTitle(brand: brand, model: model)
    }

    /// Single-line Brand + Model title, for example `Rolex Submariner`.
    static func displayTitle(brand: String?, model: String?) -> String {
        let brandLine = displayBrand(brand: brand, model: model)
        let modelLine = displayModel(brand: brand, model: model)

        if brandLine.isEmpty {
            return modelLine.isEmpty ? "Untitled watch" : modelLine
        }
        if modelLine.isEmpty || modelLine.compare(brandLine, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame {
            return brandLine
        }
        if modelLine.lowercased().hasPrefix(brandLine.lowercased() + " ") {
            return modelLine
        }
        return "\(brandLine) \(modelLine)"
    }
}
