import Foundation

enum PortfolioRange: String, CaseIterable, Identifiable, Hashable {
    case oneMonth = "1M"
    case threeMonths = "3M"
    case sixMonths = "6M"
    case oneYear = "1Y"
    case all = "ALL"

    var title: String { self == .all ? "All" : rawValue }

    var id: String { rawValue }

    var accessibilityIdentifier: String {
        "portfolio-range-\(rawValue)"
    }

    func startDate(relativeTo now: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        switch self {
        case .oneMonth:
            return calendar.date(byAdding: .month, value: -1, to: now)
        case .threeMonths:
            return calendar.date(byAdding: .month, value: -3, to: now)
        case .sixMonths:
            return calendar.date(byAdding: .month, value: -6, to: now)
        case .oneYear:
            return calendar.date(byAdding: .year, value: -1, to: now)
        case .all:
            return nil
        }
    }
}

struct PortfolioPoint: Identifiable, Hashable {
    var date: Date
    var valueCents: Int

    var id: Date { date }
}

struct PortfolioTotals: Equatable {
    var valueCents: Int
    var costCents: Int
    var gainLossCents: Int
    var gainLossTenthsOfPercent: Int?
}

enum CollectionSort: String, CaseIterable, Identifiable, Hashable {
    case value = "Value"
    case gainLoss = "Gain/Loss"
    case recentlyAdded = "Recently Added"
    case brand = "Brand"

    var id: String { rawValue }

    /// Compact rail label. `Recently Added` stays the analytics raw value.
    var title: String {
        switch self {
        case .recentlyAdded: return "Recent"
        default: return rawValue
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .value: return "collection-sort-value"
        case .gainLoss: return "collection-sort-gain"
        case .recentlyAdded: return "collection-sort-recent"
        case .brand: return "collection-sort-brand"
        }
    }
}
