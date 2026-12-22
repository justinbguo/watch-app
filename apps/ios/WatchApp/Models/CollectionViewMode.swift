import Foundation

/// How Collection displays owned watches. Persisted with `@AppStorage`.
enum CollectionViewMode: String, CaseIterable, Identifiable, Hashable {
    case list
    case twoColumn
    case threeColumn

    static let storageKey = "collectionViewMode"
    static let `default`: CollectionViewMode = .list

    var id: String { rawValue }

    /// Cycles list → two-column → three-column → list.
    var next: CollectionViewMode {
        switch self {
        case .list: return .twoColumn
        case .twoColumn: return .threeColumn
        case .threeColumn: return .list
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .twoColumn: return "collection-view-two-column"
        case .threeColumn: return "collection-view-three-column"
        case .list: return "collection-view-list"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .twoColumn: return "Two column cards"
        case .threeColumn: return "Three column cards"
        case .list: return "List"
        }
    }

    var systemImage: String {
        switch self {
        case .twoColumn: return "square.grid.2x2"
        case .threeColumn: return "square.grid.3x3"
        case .list: return "list.bullet"
        }
    }

    var columnCount: Int? {
        switch self {
        case .twoColumn: return 2
        case .threeColumn: return 3
        case .list: return nil
        }
    }

    static func resolved(from rawValue: String?) -> CollectionViewMode {
        guard let rawValue, let mode = CollectionViewMode(rawValue: rawValue) else {
            return .default
        }
        return mode
    }

    static func load(from defaults: UserDefaults = .standard) -> CollectionViewMode {
        resolved(from: defaults.string(forKey: storageKey))
    }

    static func persist(_ mode: CollectionViewMode, to defaults: UserDefaults = .standard) {
        defaults.set(mode.rawValue, forKey: storageKey)
    }

    /// UI tests start from a clean store. Keep Collection on list rows so
    /// existing `watch-row-<brand>` journeys stay deterministic.
    static func resetForUITests(defaults: UserDefaults = .standard) {
        persist(.list, to: defaults)
    }
}
