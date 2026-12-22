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

extension EnvironmentValues {
    /// False for tab roots that stay mounted in the `ZStack` but are not selected.
    var isTabActive: Bool {
        get { self[WatchTabActiveKey.self] }
        set { self[WatchTabActiveKey.self] = newValue }
    }
}

/// State-driven tab shell. Each tab keeps its `NavigationStack` mounted so
/// SwiftUI never creates a native `UITabBar` underneath `FloatingIconTabBar`.
struct RootTabView: View {
    @State private var selection: AppTab = .collection
    @StateObject private var tabBarVisibility = TabBarVisibility()

    var body: some View {
        ZStack {
            tabLayer(.collection) { CollectionView() }
            tabLayer(.wishlist) { WishlistView() }
            tabLayer(.feed) { FeedView() }
            tabLayer(.profile) { ProfileView() }
        }
        .environmentObject(tabBarVisibility)
        .tint(AppTheme.Color.accent)
        .overlay(alignment: .bottom) {
            if !tabBarVisibility.isHidden {
                FloatingIconTabBar(selection: $selection)
            }
        }
    }

    @ViewBuilder
    private func tabLayer<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        content()
            .environment(\.isTabActive, selection == tab)
            .opacity(selection == tab ? 1 : 0)
            .allowsHitTesting(selection == tab)
            .accessibilityHidden(selection != tab)
            .zIndex(selection == tab ? 1 : 0)
    }
}
