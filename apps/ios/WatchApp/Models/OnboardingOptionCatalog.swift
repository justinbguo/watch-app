import Foundation

enum MarketplaceBrand: String, Hashable, CaseIterable {
    case chrono24
    case ebay
    case bezel
    case grailzee
    case the1916Company
    case whatnot
    case redditWatchExchange
    case authorizedDealer

    var optionLabel: String {
        switch self {
        case .chrono24: return "Chrono24"
        case .ebay: return "eBay"
        case .bezel: return "Bezel"
        case .grailzee: return "Grailzee"
        case .the1916Company: return "The 1916 Company"
        case .whatnot: return "Whatnot"
        case .redditWatchExchange: return "Reddit"
        case .authorizedDealer: return "Authorized Dealer"
        }
    }

    var logoAssetName: String {
        switch self {
        case .chrono24: return "logo-chrono24"
        case .ebay: return "logo-ebay"
        case .bezel: return "logo-bezel"
        case .grailzee: return "logo-grailzee"
        case .the1916Company: return "logo-1916"
        case .whatnot: return "logo-whatnot"
        case .redditWatchExchange: return "logo-reddit"
        case .authorizedDealer: return "logo-ad"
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
        case .makers, .favoriteBrand:
            return nil
        case .yearlyTarget:
            return yearlySymbols[option]
        case .collectorGoal, .collectionYears, .priceCheckFrequency:
            return nil
        }
    }

    static func styleIconName(for question: OnboardingQuestionID, option: String) -> String? {
        switch question {
        case .collectorGoal:
            return collectorGoalIcons[option]
        case .collectionYears:
            return collectionYearIcons[option]
        case .priceCheckFrequency:
            return priceCheckIcons[option]
        default:
            return nil
        }
    }

    static func marketplace(for option: String) -> MarketplaceBrand? {
        if let match = MarketplaceBrand.allCases.first(where: { $0.optionLabel == option }) {
            return match
        }
        if option == "Reddit r/watchexchange" {
            return .redditWatchExchange
        }
        return nil
    }

    static func brand(for option: String) -> WatchmakerBrand? {
        WatchmakerBrand.named(option)
    }

    private static let collectorGoalIcons: [String: String] = [
        "Track what my collection is worth": StyleAIconName.collectionWatch,
        "Know if a price is fair": StyleAIconName.priceChart,
        "Find the next grail": StyleAIconName.grailTrophy,
        "Keep box and papers organized": StyleAIconName.boxPapers
    ]

    private static let collectionYearIcons: [String: String] = [
        "Just getting started": StyleAIconName.sparkAI,
        "1–3 years": StyleAIconName.calendarYears,
        "3–10 years": StyleAIconName.calendarYears,
        "10+ years": StyleAIconName.collectionWatch
    ]

    private static let priceCheckIcons: [String: String] = [
        "Daily": StyleAIconName.clockFrequency,
        "A few times a week": StyleAIconName.clockFrequency,
        "Monthly": StyleAIconName.priceChart,
        "Only when buying or selling": StyleAIconName.priceTag
    ]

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
