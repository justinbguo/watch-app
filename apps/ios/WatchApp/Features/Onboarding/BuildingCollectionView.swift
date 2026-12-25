import SwiftUI

/// Add Watch identifying stage. The photo gets read while the catalog spins past, then the reel stops on the match.
struct BuildingCollectionView: View {
    var sample: SampleWatchReference?
    var photoData: Data?
    /// Set once the watch is identified. The reel lands on it.
    var match: SampleWatchReference?
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var completedCount = 0
    @State private var position: CGFloat = 0
    @State private var isLanded = false
    @State private var reel = WatchCatalog.references
        .filter { WatchCatalog.bundledArtworkID(for: $0) != nil }
        .shuffled()

    private static let spin: CGFloat = 18
    private static let landing = 22

    private var steps: [WatchScanIdentifyStep] { WatchScanIdentifyProgress.steps }
    private var stageSeconds: Double { Double(LaunchConfiguration.scanIdentifyingStageDelayNanoseconds) / 1_000_000_000 }
    private var isMatched: Bool { isLanded && match != nil }

    private var headline: String {
        if isMatched { return OnboardingCopy.scanMatched }
        return steps[min(completedCount, steps.count - 1)].title
    }

    var body: some View {
        VStack(spacing: AppTheme.Space.xl) {
            Spacer(minLength: 0)
            frame
            CatalogReel(position: position, watches: reelWatches, isMatched: isMatched)
                .frame(height: 104)
            VStack(spacing: AppTheme.Space.md) {
                Text(headline)
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.WatchStage.ink)
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits([.isHeader, .updatesFrequently])
                    .accessibilityIdentifier("building-title")
                progress
            }
            .padding(.horizontal, AppTheme.Space.xl)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { WatchDetailStage().ignoresSafeArea() }
        .environment(\.colorScheme, .dark)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "building-collection")
        }
        .task { await run() }
    }

    private var frame: some View {
        let side = AppTheme.Layout.scanIdentifyFrame
        return WatchScanHeroArtwork(sample: sample, photoData: photoData, size: side, fillsPhoto: true)
            .frame(width: side, height: side)
            .overlay { if !isMatched { ScanDots(isStill: reduceMotion) } }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous))
            .overlay {
                ViewfinderCorners()
                    .stroke(
                        isMatched ? AppTheme.Color.emerald : AppTheme.WatchStage.ink,
                        style: StrokeStyle(lineWidth: isMatched ? 4 : 3, lineCap: .round, lineJoin: .round)
                    )
                    .padding(isMatched ? -6 : -12)
            }
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(steps, id: \.rawValue) { step in
                let isStarted = WatchScanIdentifyProgress.phase(for: step, completedCount: completedCount) != .pending
                Capsule()
                    .fill(AppTheme.WatchStage.ink.opacity(0.2))
                    .overlay {
                        Capsule()
                            .fill(AppTheme.Color.emerald)
                            .scaleEffect(x: isStarted ? 1 : 0, anchor: .leading)
                            .animation(.linear(duration: stageSeconds), value: isStarted)
                    }
                    .clipShape(Capsule())
                    .frame(width: 44, height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    /// The match slides into a slot that is still off screen when it arrives.
    private var reelWatches: [SampleWatchReference] {
        var watches = (0..<(Self.landing + 3)).map { reel[$0 % reel.count] }
        if let match { watches[Self.landing] = match }
        return watches
    }

    private func run() async {
        if !reduceMotion {
            withAnimation(.linear(duration: stageSeconds * Double(steps.count))) { position = Self.spin }
        }
        for _ in steps {
            for _ in 0..<4 {
                Haptics.tick(0.35)
                try? await Task.sleep(nanoseconds: LaunchConfiguration.scanIdentifyingStageDelayNanoseconds / 4)
                if Task.isCancelled { return }
            }
            withAnimation(AppTheme.Motion.standard) {
                completedCount = WatchScanIdentifyProgress.advancing(completedCount: completedCount)
            }
        }
        let landing = reduceMotion || LaunchConfiguration.isUITestMode ? 0.05 : 0.8
        withAnimation(.easeOut(duration: landing)) { position = CGFloat(Self.landing) }
        try? await Task.sleep(for: .seconds(landing))
        if Task.isCancelled { return }
        Haptics.heavyImpact()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.press, reduceMotion: reduceMotion)) { isLanded = true }
        try? await Task.sleep(nanoseconds: LaunchConfiguration.scanMatchHoldNanoseconds)
        if !Task.isCancelled { onFinished() }
    }
}

/// Catalog watches passing a fixed center slot. `position` is the index in that slot.
private struct CatalogReel: View, Animatable {
    var position: CGFloat
    let watches: [SampleWatchReference]
    let isMatched: Bool

    private let pitch: CGFloat = 92

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.WatchStage.ink.opacity(isMatched ? 0.2 : 0.1))
                .frame(width: 104, height: 104)
            ForEach(visible, id: \.self) { index in
                let offset: CGFloat = CGFloat(index) - position
                let distance: CGFloat = min(abs(offset), 3)
                CatalogWatchArtwork(sample: watches[index], size: 88)
                    .scaleEffect(CGFloat(1) - 0.12 * distance)
                    .opacity(isMatched && distance > 0.5 ? 0.15 : Double(1 - 0.28 * distance))
                    .offset(x: offset * pitch)
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }

    private var visible: [Int] {
        watches.indices.filter { abs(CGFloat($0) - position) < 3 }
    }
}

/// A grid of points that lights up in diagonal waves over the photo.
private struct ScanDots: View {
    let isStill: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { timeline in
            Canvas { context, size in
                let time = isStill ? 0 : timeline.date.timeIntervalSinceReferenceDate
                let step: CGFloat = 16
                for x in stride(from: step / 2, to: size.width, by: step) {
                    for y in stride(from: step / 2, to: size.height, by: step) {
                        let phase = (x + y) / (size.width + size.height)
                        let angle: Double = (Double(phase) - time * 0.75) * 2 * Double.pi
                        let wave = CGFloat(pow(max(0, sin(angle)), 4))
                        let radius = 1 + 1.6 * wave
                        context.fill(
                            Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                            with: .color(AppTheme.StageTag.highlight.opacity(0.12 + 0.8 * wave))
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
