import Foundation

/// How one price was found. Mirrors `PriceReport` in `supabase/functions/_shared/scan/types.ts`.
/// Never save it: eBay's listings may only be shown right after the search.
struct PriceReport: Decodable, Equatable, Sendable {
    struct Read: Decodable, Equatable, Sendable {
        var brand: String
        var name: String
        var reference: String?
        var dialColor: String
        var caseMaterial: String
        var isListed: Bool

        enum CodingKeys: String, CodingKey {
            case brand, name, reference
            case dialColor = "dial_color"
            case caseMaterial = "case_material"
            case isListed = "is_listed"
        }
    }

    struct Search: Decodable, Equatable, Sendable {
        var site: String
        var query: String
        var isGuess: Bool
        var found: Int
        var used: Int
        /// Raw reasons, so a newer server can add one.
        var dropped: [String: Int]
        var result: String

        enum CodingKeys: String, CodingKey {
            case site, query, found, used, dropped, result
            case isGuess = "is_guess"
        }

        var siteName: String { site == "ebay" ? "eBay" : "Web search" }

        var outcome: String {
            switch result {
            case "failed": return "\(siteName) did not answer."
            case "saved": return "Used an earlier search for this version."
            case "other_color": return "This version is sold in another color, so it was skipped."
            default:
                guard found > 0 else { return "Nothing found." }
                return "\(found) found, \(used) matched\(result == "priced" ? "." : ", which is too few.")"
            }
        }

        /// The commonest reasons first.
        var leftOut: String? {
            guard !dropped.isEmpty else { return nil }
            let reasons = dropped.sorted { ($1.value, $0.key) < ($0.value, $1.key) }
                .map { "\(PriceDropReason.label($0.key).lowercasedFirst) (\($0.value))" }
            return "Left out: \(reasons.joined(separator: ", "))"
        }
    }

    struct Listing: Decodable, Equatable, Sendable {
        var title: String
        var priceCents: Int
        var site: String
        var url: String
        var dropped: String?

        enum CodingKeys: String, CodingKey {
            case title, site, url, dropped
            case priceCents = "price_cents"
        }

        var link: URL? { URL(string: url).flatMap { ["https", "http"].contains($0.scheme) ? $0 : nil } }
    }

    var read: Read
    var searches: [Search]
    var listings: [Listing]
    var isSaved: Bool
    var isOwnPrice: Bool

    enum CodingKeys: String, CodingKey {
        case read, searches, listings
        case isSaved = "is_saved"
        case isOwnPrice = "is_own_price"
    }

    var counted: [Listing] { listings.filter { $0.dropped == nil } }
    var leftOut: [Listing] { listings.filter { $0.dropped != nil } }

    /// Says why the list is short or the price is not from it. `nil` when the page speaks for itself.
    var note: String? {
        if isOwnPrice { return "This price comes from our own records." }
        guard isSaved, searches.contains(where: { $0.site == "ebay" }) else { return nil }
        return "This search ran earlier. eBay listings are shown only right after a search."
    }
}

enum PriceDropReason {
    static func label(_ raw: String) -> String {
        switch raw {
        case "other_color": "Another color"
        case "special_edition": "Special edition"
        case "duplicate": "Listed twice"
        case "other_model": "Another model"
        case "other_version": "Another version"
        case "other_metal": "Another metal"
        case "part", "not_a_watch": "Part or broken"
        case "far_price": "Price far from the rest"
        case "new_stock": "New, not pre-owned"
        case "currency": "Not in US dollars"
        case "blocked_site": "Site we don’t use"
        case "not_opened": "Page not checked"
        default: "Not a match"
        }
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}

/// One answer from the price call. `report` is `nil` from an older server.
struct PriceAnswer: Decodable, Equatable, Sendable {
    var price: ScanPrice
    var report: PriceReport?
}
