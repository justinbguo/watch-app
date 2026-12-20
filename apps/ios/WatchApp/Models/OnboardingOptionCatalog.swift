import Foundation

enum MarketplaceBrand: String, Hashable, CaseIterable {
    case chrono24
    case bezel
    case grailzee
    case ebay
    case the1916Company
    case authorizedDealer
    case whatnot
    case redditWatchExchange

    var optionLabel: String {
        switch self {
        case .chrono24: return "Chrono24"
        case .bezel: return "Bezel"
        case .grailzee: return "Grailzee"
        case .ebay: return "eBay"
        case .the1916Company: return "The 1916 Company"
        case .authorizedDealer: return "Authorized Dealer"
        case .whatnot: return "Whatnot"
        case .redditWatchExchange: return "Reddit r/watchexchange"
        }
    }
}

enum OnboardingOptionCatalog {
    static func symbolName(for question: OnboardingQuestionID, option: String) -> String? {
        switch question {
        case .watchCount:
            return watchCountSymbols[option]
        case .frustrations:
            return frustrationSymbols[option]
        case .buyLocation:
            return nil
        case .buyFrequency:
            return frequencySymbols[option]
        case .priceRange:
            return priceSymbols[option]
        case .makers:
            return "applewatch"
        case .yearlyTarget:
            return yearlySymbols[option]
        }
    }

    static func marketplace(for option: String) -> MarketplaceBrand? {
        MarketplaceBrand.allCases.first { $0.optionLabel == option }
    }

    private static let watchCountSymbols: [String: String] = [
        "None yet": "plus.circle",
        "1": "1.circle",
        "2–5": "square.stack",
        "6–10": "square.stack.3d.up",
        "More than 10": "archivebox"
    ]

    private static let frustrationSymbols: [String: String] = [
        "Tracking what my watches are worth": "chart.line.uptrend.xyaxis",
        "Knowing if a price is fair": "checkmark.seal",
        "Losing track of what I own": "tray.full",
        "Finding the next watch": "magnifyingglass",
        "Keeping box and papers organized": "shippingbox"
    ]

    private static let frequencySymbols: [String: String] = [
        "Every few years": "calendar",
        "About once a year": "clock",
        "2–3 times a year": "arrow.triangle.2.circlepath",
        "Quarterly or more": "bolt"
    ]

    private static let priceSymbols: [String: String] = [
        "Under $1,000": "tag",
        "$1,000 – $5,000": "tag.fill",
        "$5,000 – $15,000": "banknote",
        "$15,000+": "sparkles"
    ]

    private static let yearlySymbols: [String: String] = [
        "1 watch": "1.circle",
        "2–3 watches": "2.circle",
        "4–6 watches": "4.circle",
        "7+ watches": "infinity"
    ]
}
