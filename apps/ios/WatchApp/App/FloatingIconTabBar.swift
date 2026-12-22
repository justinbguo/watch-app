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
        .background {
            SoftEnamelFill(kind: .porcelain, shape: .capsule, isPressed: false)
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
            withAnimation(AppTheme.Motion.snappy) {
                selection = tab
            }
        } label: {
            SoftEnamelLabel(
                content: .icon(tab.systemImage),
                size: .tab,
                kind: isSelected ? .emerald : .porcelain,
                foreground: isSelected ? AppTheme.Color.buttonLabel : AppTheme.Color.textTertiary
            )
            .frame(width: AppTheme.Layout.tabSelectedWidth, height: AppTheme.Layout.tabSelectedHeight)
        }
        .buttonStyle(SoftEnamelTabButtonStyle(isSelected: isSelected))
        .accessibilityLabel(tab.title)
        .accessibilityIdentifier(tab.accessibilityIdentifier)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Press feedback for tab icons. Selected tabs keep the emerald enamel capsule.
struct SoftEnamelTabButtonStyle: ButtonStyle {
    var isSelected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                if isSelected {
                    SoftEnamelFill(kind: .emerald, shape: .capsule, isPressed: configuration.isPressed)
                }
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? AppTheme.SoftEnamel.pressedScale : 1)
            .offset(y: configuration.isPressed && !reduceMotion ? AppTheme.SoftEnamel.pressedSettle : 0)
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

