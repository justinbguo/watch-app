import Foundation

/// One-tap notes. They live in the note text, separated by commas, so collectors can edit them by hand.
enum WatchNoteTag {
    /// Each group sits under the question it answers on Confirm Watch.
    static let condition = ["Never polished", "Just serviced", "Needs service", "Under warranty"]
    static let extras = ["Extra straps", "Spare links"]
    static let origin = ["Bought new", "Pre-owned", "Gift", "Inherited", "First owner"]
    static let personal = [
        "Daily wear", "Special occasions", "Grail", "Limited edition", "Vintage", "Keeping forever", "Might sell"
    ]
    static let all = condition + extras + origin + personal

    struct Marketplace: Identifiable {
        let name: String
        let logo: String
        var id: String { name }
    }

    static let marketplaces = [
        Marketplace(name: "Chrono24", logo: "market-chrono24"),
        Marketplace(name: "eBay", logo: "market-ebay"),
        Marketplace(name: "Bob’s Watches", logo: "market-bobs-watches"),
        Marketplace(name: "The 1916 Company", logo: "market-1916-company"),
        Marketplace(name: "Hodinkee", logo: "market-hodinkee"),
        Marketplace(name: "Watchfinder", logo: "market-watchfinder"),
        Marketplace(name: "Jomashop", logo: "market-jomashop"),
        Marketplace(name: "Facebook Marketplace", logo: "market-facebook"),
        Marketplace(name: "r/Watchexchange", logo: "market-reddit")
    ]

    static let customLimit = 24

    /// A comma would split the tag in two, because notes are comma separated.
    static func cleaned(_ text: String) -> String {
        let words = text.replacingOccurrences(of: ",", with: " ").split(whereSeparator: \.isWhitespace)
        return String(words.joined(separator: " ").prefix(customLimit)).trimmingCharacters(in: .whitespaces)
    }

    /// The tag that already has this name, whatever its case.
    static func existing(_ name: String, custom: [String]) -> String? {
        (all + marketplaces.map(\.name) + custom).first { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// Picking one side drops the other.
    private static let opposites = [
        ["Bought new", "Pre-owned"], ["First owner", "Pre-owned"], ["First owner", "Inherited"],
        ["Bought new", "Inherited"], ["Just serviced", "Needs service"], ["Keeping forever", "Might sell"]
    ]

    static func parts(of notes: String) -> [String] {
        notes.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func toggling(_ tag: String, in notes: String) -> String {
        var parts = parts(of: notes)
        if parts.contains(tag) {
            parts.removeAll { $0 == tag }
        } else {
            // A watch comes from one place.
            let markets = marketplaces.map(\.name)
            if markets.contains(tag) { parts.removeAll(where: markets.contains) }
            let dropped = opposites.filter { $0.contains(tag) }.flatMap { $0 }
            parts.removeAll(where: dropped.contains)
            parts.append(tag)
        }
        return parts.joined(separator: ", ")
    }
}
