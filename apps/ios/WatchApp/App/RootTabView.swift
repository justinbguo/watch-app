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

struct RootTabView: View {
    @State private var selection: AppTab = .collection
    @StateObject private var tabBarVisibility = TabBarVisibility()

    var body: some View {
        TabView(selection: $selection) {
            CollectionView()
                .tag(AppTab.collection)
                .toolbar(.hidden, for: .tabBar)

            WishlistView()
                .tag(AppTab.wishlist)
                .toolbar(.hidden, for: .tabBar)

            FeedView()
                .tag(AppTab.feed)
                .toolbar(.hidden, for: .tabBar)

            ProfileView()
                .tag(AppTab.profile)
                .toolbar(.hidden, for: .tabBar)
        }
        .environmentObject(tabBarVisibility)
        .toolbar(.hidden, for: .tabBar)
        .tint(AppTheme.Color.accent)
        .overlay(alignment: .bottom) {
            if !tabBarVisibility.isHidden {
                FloatingIconTabBar(selection: $selection)
            }
        }
    }
}
