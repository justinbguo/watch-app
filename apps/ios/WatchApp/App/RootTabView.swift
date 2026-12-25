import Combine
import SwiftUI

@MainActor
final class TabBarVisibility: ObservableObject {
    @Published private(set) var hiddenCount = 0

    var isHidden: Bool { hiddenCount > 0 }

    func hide() {
        hiddenCount += 1
    }

    func show() {
        hiddenCount = max(0, hiddenCount - 1)
    }
}

private struct WatchTabActiveKey: EnvironmentKey {
    static let defaultValue = true
}

/// The selected tab. Only `RootTabView` observes it, so a switch does not re-render the tabs.
@MainActor
final class TabSelection: ObservableObject {
    @Published private(set) var current: AppTab = .collection
    /// Sends when code selects the tab that is already open.
    let reselected = PassthroughSubject<AppTab, Never>()

    func select(_ tab: AppTab) {
        if tab == current {
            reselected.send(tab)
        } else {
            current = tab
        }
    }
}

private struct TabSelectionKey: EnvironmentKey {
    static let defaultValue: TabSelection? = nil
}

extension EnvironmentValues {
    /// Switches tabs from inside a page.
    var tabSelection: TabSelection? {
        get { self[TabSelectionKey.self] }
        set { self[TabSelectionKey.self] = newValue }
    }

    /// False for tab roots that stay mounted in the `ZStack` but are not selected.
    var isTabActive: Bool {
        get { self[WatchTabActiveKey.self] }
        set { self[WatchTabActiveKey.self] = newValue }
    }
}

/// State-driven tab shell. Each tab keeps its `NavigationStack` mounted so
/// SwiftUI never creates a native `UITabBar` underneath `FloatingIconTabBar`.
struct RootTabView: View {
    @StateObject private var tabs = TabSelection()
    @StateObject private var tabBarVisibility = TabBarVisibility()
    @StateObject private var tour = AppTour()

    var body: some View {
        ZStack {
            ForEach(AppTab.allCases) { tab in
                let isSelected = tabs.current == tab
                TabRoot(tab: tab)
                    .equatable()
                    .environment(\.isTabActive, isSelected)
                    .opacity(isSelected ? 1 : 0)
                    .allowsHitTesting(isSelected)
                    .accessibilityHidden(!isSelected)
                    .zIndex(isSelected ? 1 : 0)
            }
        }
        .environmentObject(tabBarVisibility)
        .environment(\.tabSelection, tabs)
        .tint(AppTheme.Color.accent)
        .overlay(alignment: .bottom) {
            if !tabBarVisibility.isHidden {
                FloatingIconTabBar(selection: tabs.current, onSelect: tabs.select)
            }
        }
        .environment(\.appTour, tour)
        .overlay {
            AppTourOverlay(tour: tour) { tab in
                // Selecting the open tab would scroll it.
                if tabs.current != tab { tabs.select(tab) }
            }
        }
    }
}

/// Equatable, so a tab switch never rebuilds the content of the other tabs.
private struct TabRoot: View, Equatable {
    let tab: AppTab

    var body: some View {
        switch tab {
        case .collection: CollectionView()
        case .wishlist: WishlistView()
        case .feed: FeedView()
        case .leaderboard: LeaderboardView()
        case .profile: ProfileView()
        }
    }
}
