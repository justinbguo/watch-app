import Foundation

/// Offline assistance for a collector's own description. Suggestions never supply a valuation.
enum ManualWatchEntry {
    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func canContinue(brand: String, model: String) -> Bool {
        !trimmed(brand).isEmpty && !trimmed(model).isEmpty
    }

    static func brands(matching query: String, in brands: [String] = WatchCatalog.brands) -> [String] {
        let key = trimmed(query)
        return Array(brands.filter { key.isEmpty || $0.localizedStandardContains(key) }.prefix(6))
    }

    static func suggestions(brand: String, model: String, reference: String,
                            in catalog: [SampleWatchReference] = WatchCatalog.listed) -> [SampleWatchReference] {
        let brand = trimmed(brand), model = trimmed(model), reference = trimmed(reference)
        guard !brand.isEmpty || !model.isEmpty || !reference.isEmpty else { return [] }
        return Array(catalog.filter {
            (brand.isEmpty || $0.brand.localizedStandardContains(brand)) &&
            (model.isEmpty || $0.model.localizedStandardContains(model)) &&
            (reference.isEmpty || $0.referenceNumber.localizedStandardContains(reference))
        }.prefix(4))
    }

    static func selection(_ selected: SampleWatchReference?, matchesBrand brand: String,
                          model: String, reference: String) -> SampleWatchReference? {
        guard let selected,
              trimmed(brand).localizedCaseInsensitiveCompare(selected.brand) == .orderedSame,
              trimmed(model).localizedCaseInsensitiveCompare(selected.model) == .orderedSame,
              trimmed(reference).localizedCaseInsensitiveCompare(selected.referenceNumber) == .orderedSame else { return nil }
        return selected
    }

    static func identification(brand: String, model: String, reference: String,
                               selected: SampleWatchReference?) -> WatchIdentificationResult {
        let match = selection(selected, matchesBrand: brand, model: model, reference: reference)
        var result = WatchIdentificationResult.manual
        result.brand = trimmed(brand)
        result.model = trimmed(model)
        result.referenceNumber = trimmed(reference)
        result.catalogID = match?.catalogID
        result.artworkStyle = match?.artworkStyle ?? .generic
        return result
    }

    /// Bound input before integer conversion; never turn malformed or negative text into a different amount.
    static func amountCents(_ text: String) -> Int? {
        let raw = trimmed(text)
        guard raw.count <= 32,
              raw.range(of: #"^\$?(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]{1,2})?$"#, options: .regularExpression) != nil else { return nil }
        let digits = raw.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "")
        guard let amount = Decimal(string: digits, locale: Locale(identifier: "en_US_POSIX")),
              amount <= Decimal(9_999_999_999) + Decimal(99) / 100 else { return nil }
        return CurrencyMath.cents(fromDollars: amount)
    }

    static func amountError(_ text: String, label: String) -> String? {
        guard !trimmed(text).isEmpty, amountCents(text) == nil else { return nil }
        return "Enter a valid \(label.lowercased()) in USD, or leave it blank."
    }
}
