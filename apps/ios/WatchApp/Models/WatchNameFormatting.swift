import Foundation

/// Display helpers for watch brand and model lines.
enum WatchNameFormatting {
    /// Model line for a two-line brand / model stack.
    /// When `model` already starts with `brand`, the brand prefix is removed
    /// so Collection can show "Tudor" above "Black Bay 58".
    static func displayModel(brand: String?, model: String?) -> String {
        let trimmedModel = (model ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = (brand ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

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
}
