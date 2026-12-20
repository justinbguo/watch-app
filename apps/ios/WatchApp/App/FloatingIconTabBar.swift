import SwiftUI

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case collection
    case wishlist
    case feed
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .collection: return "Collection"
        case .wishlist: return "Wishlist"
        case .feed: return "Feed"
        case .profile: return "Profile"
        }
    }

    var systemImage: String {
        switch self {
        case .collection: return "watch.analog"
        case .wishlist: return "heart"
        case .feed: return "rectangle.stack"
        case .profile: return "person.crop.circle"
        }
    }

    var accessibilityIdentifier: String { "tab-\(rawValue)" }
}

struct FloatingIconTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.vertical, AppTheme.Space.xs)
        .background(
            Capsule(style: .continuous)
                .fill(AppTheme.Color.surface)
                .shadow(color: AppTheme.Color.textPrimary.opacity(0.10), radius: 18, y: 8)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(AppTheme.Color.hairline, lineWidth: AppTheme.Stroke.hairline)
        )
        .padding(.horizontal, AppTheme.Space.xl)
        .padding(.bottom, AppTheme.Space.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("floating-icon-tab-bar")
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            guard selection != tab else { return }
            Haptics.selection()
            selection = tab
        } label: {
            Image(systemName: tab.systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isSelected ? AppTheme.Color.accent : AppTheme.Color.textTertiary)
                .frame(width: 52, height: 44)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? AppTheme.Color.accentMuted : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityIdentifier(tab.accessibilityIdentifier)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

struct HideFloatingTabBarModifier: ViewModifier {
    @EnvironmentObject private var tabBarVisibility: TabBarVisibility

    func body(content: Content) -> some View {
        content
            .onAppear { tabBarVisibility.hide() }
            .onDisappear { tabBarVisibility.show() }
    }
}

extension View {
    func watchHidesTabBar() -> some View {
        modifier(HideFloatingTabBarModifier())
    }
}

