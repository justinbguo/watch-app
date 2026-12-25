import SwiftUI

/// First-run tour. It dims the app, lights up one control at a time, and opens the tab each stop talks about.
@MainActor
final class AppTour: ObservableObject {
    enum Stop: String, CaseIterable {
        case addWatch = "add_watch"
        case search
        case feed
        case profile

        var tab: AppTab {
            switch self {
            case .addWatch, .search: return .collection
            case .feed: return .feed
            case .profile: return .profile
            }
        }

        var spotlightsTab: Bool { self == .feed || self == .profile }

        /// Search lives inside the camera, so its stop keeps the Add button lit.
        var target: Stop { self == .search ? .addWatch : self }

        var title: String {
            switch self {
            case .addWatch: return "Add a watch"
            case .search: return "No watch on you? Search"
            case .feed: return "See what others wear"
            case .profile: return "This is you"
            }
        }

        var message: String {
            switch self {
            case .addWatch: return "Point your camera at the dial. We find the model and what it’s worth."
            case .search: return "Tap the magnifying glass in the camera to find any watch by name or reference."
            case .feed: return "Wrist shots from other collectors. Bring in three friends to post your own."
            case .profile: return "Your collection, your wishlist, and your posts. Settings are at the top."
            }
        }
    }

    @Published private(set) var stop: Stop?
    /// Frames in screen coordinates, reported by `tourTarget`.
    @Published private(set) var frames: [Stop: CGRect] = [:]

    func report(_ frame: CGRect, for target: Stop) {
        if frames[target] != frame { frames[target] = frame }
    }

    func start() { stop = Stop.allCases.first }

    /// False after the last stop.
    func advance() -> Bool {
        guard let stop, let index = Stop.allCases.firstIndex(of: stop), index + 1 < Stop.allCases.count else { return false }
        self.stop = Stop.allCases[index + 1]
        return true
    }

    func end() { stop = nil }
}

private struct AppTourKey: EnvironmentKey {
    static let defaultValue: AppTour? = nil
}

extension EnvironmentValues {
    var appTour: AppTour? {
        get { self[AppTourKey.self] }
        set { self[AppTourKey.self] = newValue }
    }
}

private struct TourTargetModifier: ViewModifier {
    let stop: AppTour.Stop?
    @Environment(\.appTour) private var tour

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            if let stop { tour?.report(frame, for: stop) }
        }
    }
}

extension View {
    /// Marks a control the tour can light up.
    func tourTarget(_ stop: AppTour.Stop?) -> some View {
        modifier(TourTargetModifier(stop: stop))
    }
}

/// Sits above the tabs. It waits for the paywall and the reminder pop-up to close before it starts.
struct AppTourOverlay: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var tour: AppTour
    var onSelectTab: (AppTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var canStart: Bool {
        appState.onboarding.tourPending && !appState.shouldShowOnboarding
            && appState.paywallPlacement == nil && !appState.showNotificationPrompt
    }

    var body: some View {
        GeometryReader { proxy in
            if let stop = tour.stop {
                let hole = spotlight(stop)
                ZStack(alignment: .topLeading) {
                    TourDim(hole: hole)
                        .fill(.black.opacity(0.72), style: FillStyle(eoFill: true))
                        .contentShape(Rectangle())
                        .onTapGesture(perform: next)
                        .accessibilityHidden(true)
                    RoundedRectangle(cornerRadius: TourDim.radius(for: hole), style: .continuous)
                        .stroke(AppTheme.Color.emerald, lineWidth: 2)
                        .frame(width: hole.width, height: hole.height)
                        .offset(x: hole.minX, y: hole.minY)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    card(stop, hole: hole, screen: proxy.size)
                }
                .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .task(id: canStart) {
            guard canStart, tour.stop == nil else { return }
            try? await Task.sleep(for: .milliseconds(700))
            if Task.isCancelled { return }
            onSelectTab(.collection)
            appState.track("tour_started")
            withAnimation(motion) { tour.start() }
        }
    }

    private var motion: Animation? { AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion) }

    private func spotlight(_ stop: AppTour.Stop) -> CGRect {
        (tour.frames[stop.target] ?? .zero).insetBy(dx: -6, dy: -6)
    }

    /// The card takes the side of the screen with more room.
    private func card(_ stop: AppTour.Stop, hole: CGRect, screen: CGSize) -> some View {
        let isAbove = hole.midY > screen.height / 2
        return VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            if stop == .search { TourCameraPreview() }
            Text(stop.title)
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("tour-title")
            Text(stop.message)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: AppTheme.Space.xs) {
                ForEach(AppTour.Stop.allCases, id: \.self) { dot in
                    Capsule()
                        .fill(dot == stop ? AppTheme.Color.emerald : AppTheme.Color.hairline)
                        .frame(width: dot == stop ? 18 : 6, height: 6)
                }
                Spacer(minLength: AppTheme.Space.md)
                Button(action: next) {
                    Text(stop == AppTour.Stop.allCases.last ? "Done" : "Next")
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(AppTheme.Color.buttonLabel)
                        .padding(.horizontal, AppTheme.Space.lg)
                        .frame(minHeight: AppTheme.TapTarget.minimum)
                        .background(AppTheme.Color.buttonFill, in: Capsule())
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityIdentifier("tour-next")
            }
        }
        .padding(AppTheme.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Color.surface, in: RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .overlay(alignment: .topTrailing) {
            CloseIconButton(accessibilityID: "tour-close") { finish(completed: false) }
                .padding(AppTheme.Space.xs)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .frame(
            maxWidth: .infinity,
            maxHeight: isAbove ? max(hole.minY - AppTheme.Space.md, 0) : .infinity,
            alignment: isAbove ? .bottom : .top
        )
        .padding(.top, isAbove ? 0 : hole.maxY + AppTheme.Space.md)
        .accessibilityAddTraits(.isModal)
    }

    private func next() {
        Haptics.selection()
        var hasNext = false
        withAnimation(motion) { hasNext = tour.advance() }
        if let stop = tour.stop, hasNext {
            onSelectTab(stop.tab)
        } else {
            finish(completed: true)
        }
    }

    private func finish(completed: Bool) {
        appState.finishTour(completed: completed, lastStop: tour.stop?.rawValue)
        if completed { Haptics.success() }
        withAnimation(motion) { tour.end() }
        onSelectTab(.collection)
    }
}

/// Fills the screen except the lit control.
private struct TourDim: Shape {
    var hole: CGRect

    /// Round for tabs and buttons, card-shaped for a taller row.
    static func radius(for hole: CGRect) -> CGFloat {
        hole.height > 72 ? AppTheme.Radius.md + 6 : hole.height / 2
    }

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(hole.minX, hole.minY), .init(hole.width, hole.height)) }
        set {
            hole = CGRect(x: newValue.first.first, y: newValue.first.second, width: newValue.second.first, height: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: Self.radius(for: hole), height: Self.radius(for: hole)), style: .continuous)
        return path
    }
}

/// The bottom of the Add Watch camera with its search glyph lit. A drawing, so the tour never asks for the camera.
private struct TourCameraPreview: View {
    var body: some View {
        HStack {
            Image(systemName: "photo")
                .foregroundStyle(.white.opacity(0.4))
                .frame(maxWidth: .infinity)
            Circle()
                .fill(.white.opacity(0.4))
                .padding(4)
                .overlay { Circle().stroke(.white.opacity(0.4), lineWidth: 2) }
                .frame(width: 44, height: 44)
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .overlay { Circle().stroke(AppTheme.Color.emerald, lineWidth: 2) }
                .frame(maxWidth: .infinity)
        }
        .font(.system(size: 20, weight: .semibold))
        .padding(.vertical, AppTheme.Space.md)
        .background(.black, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        .padding(.trailing, AppTheme.TapTarget.minimum)
        .accessibilityHidden(true)
    }
}
