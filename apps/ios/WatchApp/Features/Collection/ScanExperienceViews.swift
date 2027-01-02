import SwiftUI

enum ScanWaitingKind {
    case identity, price

    var titles: [String] {
        switch self {
        case .identity: ["Identifying your watch…", "Reading the details…", "Connecting the clues…"]
        case .price: ["Finding its price…", "Checking the market…", "Comparing similar watches…"]
        }
    }
    var accessibleTitle: String { self == .identity ? "Identifying your watch" : "Finding its price" }
}

/// Cycles focus copy, never a percentage or a claim that a backend step completed.
struct ScanWaitingHeadline: View {
    var kind: ScanWaitingKind
    var identifier: String
    @State private var index = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Reserve the tallest phrase so the photograph and controls never jump.
            ForEach(kind.titles, id: \.self) { Text($0).hidden().accessibilityHidden(true) }
            Text(kind.titles[index])
                .contentTransition(.opacity)
                .accessibilityLabel(kind.accessibleTitle)
                .accessibilityValue(kind.titles[index])
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(identifier)
        }
        .font(AppTheme.Typography.inter(size: 32, weight: .medium, relativeTo: .title))
        .tracking(AppTheme.Tracking.stepTitle)
        .foregroundStyle(AppTheme.Color.textPrimary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 340)
        .task(id: scenePhase) {
            guard scenePhase == .active, !LaunchConfiguration.shortensScan else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2.8)) } catch { return }
                withAnimation(.easeInOut(duration: reduceMotion ? 0.18 : 0.32)) {
                    index = (index + 1) % kind.titles.count
                }
            }
        }
    }
}

/// Small alternating movement keeps the real subject readable while work is in flight.
struct ScanWaitingFloat: ViewModifier {
    var distance: CGFloat = 6
    var tilt: Double = 1
    var reversed = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if scenePhase == .active, !reduceMotion, !LaunchConfiguration.shortensScan {
            content.phaseAnimator([false, true]) { view, raised in
                view
                    .offset(y: (raised != reversed ? -1 : 1) * distance)
                    .rotationEffect(.degrees((raised != reversed ? -1 : 1) * tilt))
            } animation: { _ in .easeInOut(duration: 2.8) }
        } else { content }
    }
}

/// Quiet studio lighting shared by inspection, reveal, pricing and the saved watch.
struct ScanStudioLight: View {
    var body: some View {
        RadialGradient(
            colors: [AppTheme.Color.surface.opacity(0.9), AppTheme.Color.canvas],
            center: UnitPoint(x: 0.5, y: 0.43), startRadius: 16, endRadius: 340
        )
        .background(AppTheme.Color.canvas)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One watch moves between the reveal, the search and its saved composition.
struct ScanWatchContinuity: ViewModifier {
    var namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let namespace, !reduceMotion {
            content.matchedGeometryEffect(id: "scan-watch", in: namespace)
        } else { content }
    }
}

/// Decorative light, never an indication of percentage or detection progress.
struct ScanOpticalPass: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if !reduceMotion, scenePhase == .active, !LaunchConfiguration.shortensScan {
            GeometryReader { proxy in
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .white.opacity(0.30)], startPoint: .top, endPoint: .bottom)
                    Rectangle().fill(AppTheme.Color.accent.opacity(0.55)).frame(height: 1)
                    LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom)
                }
                    .frame(height: proxy.size.height * 0.26)
                    .phaseAnimator([false, true]) { light, passed in
                        light.offset(y: passed ? proxy.size.height : -proxy.size.height * 0.26)
                    } animation: { _ in .easeInOut(duration: 2.8) }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Uses only the two photographs actually supplied by the collector.
struct ScanInspectionPhotos: View {
    let front: Data
    var back: Data?
    var namespace: Namespace.ID?
    var size: CGFloat

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            ZStack {
                if let back {
                    ScanCapturedPhoto(data: back, size: size * 0.43)
                        .rotationEffect(.degrees(8))
                        .offset(x: size * 0.31, y: -size * 0.16)
                        .modifier(ScanWaitingFloat(distance: 10, tilt: 2, reversed: true))
                }
                ScanCapturedPhoto(data: front, size: size * 0.86, namespace: namespace)
                    .overlay { ScanOpticalPass().clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg)) }
                    .rotationEffect(.degrees(-4))
                    .offset(x: back == nil ? 0 : -size * 0.07)
                    .shadow(color: .black.opacity(0.12), radius: 16, x: 4, y: 12)
                    .modifier(ScanWaitingFloat())
            }
            .frame(width: size, height: size)
            HStack(spacing: AppTheme.Space.sm) {
                captured("Front")
                if back != nil { captured("Caseback") }
            }
        }
    }

    private func captured(_ title: String) -> some View {
        Label(title, systemImage: "checkmark")
            .font(AppTheme.Typography.caption)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.xs)
            .background(AppTheme.Color.surface, in: Capsule())
            .accessibilityLabel("\(title) photo captured")
    }
}

/// Separate from the result: the user sees a result only after the request resolves.
struct ScanPriceSearchView: View {
    let result: WatchScanResultModel
    var photoData: Data?
    var picture: WatchPicture?
    var namespace: Namespace.ID?
    var onCancel: () -> Void
    var onClose: () -> Void
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    ScanWaitingHeadline(kind: .price, identifier: "scan-price-search-title")

                    Spacer(minLength: AppTheme.Space.sm)
                    composition(size: min(310, max(200, proxy.size.height * 0.48)))
                    Text(result.displayName)
                        .font(AppTheme.Typography.headline)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: AppTheme.Space.sm) {
                        HStack(spacing: AppTheme.Space.sm) {
                            ProgressView().tint(AppTheme.Color.accent).accessibilityHidden(true)
                            Text("Checking prices and availability")
                                .font(AppTheme.Typography.callout)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, AppTheme.Space.md)
                    Spacer(minLength: AppTheme.Space.sm)
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.vertical, AppTheme.Space.md)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                CircularIconButton(systemImage: "chevron.left", accessibilityID: "scan-price-back", accessibilityLabel: "Cancel price search", action: onCancel)
                Spacer()
                CloseIconButton(accessibilityID: "add-watch-close", action: onClose)
            }.padding(.horizontal, AppTheme.Space.md)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.canvas) {
                TextLinkButton(title: "Cancel search", accessibilityID: "scan-price-cancel", action: onCancel)
                    .frame(maxWidth: .infinity)
            }
        }
        .background { ScanPageBackground().ignoresSafeArea() }
        .foregroundStyle(AppTheme.Color.textPrimary)
        .background(alignment: .topLeading) { AccessibilityStageMarker(identifier: "scan-price-search") }
    }

    private func composition(size: CGFloat) -> some View {
        ZStack {
            HStack(spacing: size * 0.29) {
                listing(size: size * 0.30).rotationEffect(.degrees(-9))
                    .modifier(ScanWaitingFloat(distance: 12, tilt: 3, reversed: true))
                listing(size: size * 0.30).rotationEffect(.degrees(9))
                    .modifier(ScanWaitingFloat(distance: 12, tilt: 3))
            }
            .offset(y: size * 0.07)
            WatchArtworkView(
                brand: result.brand, reference: result.referenceNumber, slug: result.sample?.id,
                picture: picture, ownPhoto: photoData, size: size, presentation: .plain
            )
            .shadow(color: .black.opacity(0.14), radius: 12, x: 4, y: 12)
            .modifier(ScanWatchContinuity(namespace: namespace))
            .modifier(ScanWaitingFloat(distance: 5, tilt: 0))
        }
        .frame(maxWidth: .infinity)
        .frame(height: size + AppTheme.Space.md)
        .accessibilityHidden(true)
    }

    private func listing(size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            WatchArtworkView(
                brand: result.brand, reference: result.referenceNumber, slug: result.sample?.id,
                picture: picture, ownPhoto: photoData, size: size * 0.8, presentation: .plain
            ).frame(maxWidth: .infinity)
            Capsule().fill(AppTheme.Color.surfaceSecondary).frame(height: 5)
            Capsule().fill(AppTheme.Color.surfaceSecondary).frame(width: size * 0.5, height: 5)
        }
        .padding(AppTheme.Space.sm)
        .frame(width: size)
        .background(AppTheme.Color.surface, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md))
        .overlay { ScanOpticalPass().clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md)) }
        .shadow(color: .black.opacity(0.06), radius: 12, y: 8)
    }
}
