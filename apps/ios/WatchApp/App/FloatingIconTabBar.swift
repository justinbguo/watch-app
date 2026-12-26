import SwiftUI

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case collection
    case wishlist
    case feed
    case leaderboard
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .collection: return "Collection"
        case .wishlist: return "Wishlist"
        case .feed: return "Feed"
        case .leaderboard: return "Leaderboard"
        case .profile: return "Profile"
        }
    }

    var systemImage: String {
        switch self {
        case .collection: return "watch.analog"
        case .wishlist: return "heart"
        case .feed: return "rectangle.stack"
        case .leaderboard: return "globe"
        case .profile: return "person.crop.circle"
        }
    }

    var accessibilityIdentifier: String { "tab-\(rawValue)" }
}

struct FloatingIconTabBar: View {
    let selection: AppTab
    let onSelect: (AppTab) -> Void

    var body: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.vertical, AppTheme.Space.xs)
        .background {
            Capsule(style: .continuous)
                .fill(AppTheme.Color.tabBarFill)
                .shadow(color: Color.black.opacity(0.18), radius: 16, y: 6)
        }
        .padding(.horizontal, AppTheme.Space.xl)
        .padding(.bottom, AppTheme.Space.xs)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "floating-icon-tab-bar")
        }
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            guard selection != tab else { return }
            Haptics.selection()
            // The page swaps at once. Only the pill in the bar animates.
            onSelect(tab)
        } label: {
            Image(systemName: tab.systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isSelected ? AppTheme.Color.tabBarSelectedIcon : AppTheme.Color.tabBarInactiveIcon)
                .offset(ButtonGlyph.opticalOffset(for: tab.systemImage))
                .frame(width: AppTheme.Layout.tabSelectedWidth, height: AppTheme.Layout.tabSelectedHeight)
        }
        .buttonStyle(FlatButtonTabButtonStyle(isSelected: isSelected))
        .tourTarget(AppTour.Stop.allCases.first { $0.tab == tab && $0.spotlightsTab })
        .accessibilityLabel(tab.title)
        .accessibilityIdentifier(tab.accessibilityIdentifier)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Press feedback for tab icons. Selected tabs use a neutral elevated capsule.
struct FlatButtonTabButtonStyle: ButtonStyle {
    var isSelected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(AppTheme.Color.tabBarSelectedFill)
                }
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? AppTheme.FlatButton.pressedScale : 1)
            .opacity(configuration.isPressed ? 0.94 : 1)
            .animation(AppTheme.Motion.snappy, value: isSelected)
            .animation(AppTheme.Motion.press, value: configuration.isPressed)
    }
}

struct HideFloatingTabBarModifier: ViewModifier {
    @EnvironmentObject private var tabBarVisibility: TabBarVisibility
    @Environment(\.isTabActive) private var isTabActive
    @State private var didHide = false

    func body(content: Content) -> some View {
        content
            .onAppear { syncVisibility() }
            .onDisappear { releaseIfNeeded() }
            .onChange(of: isTabActive) { _, _ in
                syncVisibility()
            }
    }

    private func syncVisibility() {
        if isTabActive {
            guard !didHide else { return }
            tabBarVisibility.hide()
            didHide = true
        } else {
            releaseIfNeeded()
        }
    }

    private func releaseIfNeeded() {
        guard didHide else { return }
        tabBarVisibility.show()
        didHide = false
    }
}

extension View {
    func watchHidesTabBar() -> some View {
        modifier(HideFloatingTabBarModifier())
    }
}
