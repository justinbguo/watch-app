import SwiftUI

/// Add Watch identifying stage. The photo gets read while the catalog spins past, then the reel stops on the match.
struct BuildingCollectionView: View {
    var sample: SampleWatchReference?
    var photoData: Data?
    /// `nil` until the scan answers. The reel keeps moving until then.
    var outcome: ReelOutcome?
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var completedCount = 0
    @State private var position: CGFloat = 0
    @State private var isLanded = false
    /// The slot that holds the answer, set while it is still off screen.
    @State private var landing: Int?
    /// `run` outlives the view value it started with, so it reads the outcome from here.
    @State private var arrived: ReelOutcome?
    @State private var reel = WatchCatalog.references
        .filter { WatchCatalog.bundledArtworkID(for: $0) != nil }
        .shuffled()

    private static let spin: CGFloat = 18
    /// Slots between the last spin and the answer.
    private static let runway = 4

    private var steps: [WatchScanIdentifyStep] { WatchScanIdentifyProgress.steps }
    private var stageSeconds: Double { Double(LaunchConfiguration.scanIdentifyingStageDelayNanoseconds) / 1_000_000_000 }

    private var headline: String {
        if isLanded { return OnboardingCopy.scanMatched }
        return steps[min(completedCount, steps.count - 1)].title
    }

    var body: some View {
        VStack(spacing: AppTheme.Space.xl) {
            Spacer(minLength: 0)
            frame
            CatalogReel(position: position, landing: landing, outcome: arrived, watches: reel, isMatched: isLanded)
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
        .onChange(of: outcome, initial: true) { _, new in arrived = new }
        .task { await run() }
    }

    private var frame: some View {
        let side = AppTheme.Layout.scanIdentifyFrame
        return WatchScanHeroArtwork(sample: sample, photoData: photoData, size: side, fillsPhoto: true)
            .frame(width: side, height: side)
            .overlay { if !isLanded { ScanDots(isStill: reduceMotion) } }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous))
            .overlay {
                ViewfinderCorners()
                    .stroke(
                        isLanded ? AppTheme.Color.emerald : AppTheme.WatchStage.ink,
                        style: StrokeStyle(lineWidth: isLanded ? 4 : 3, lineCap: .round, lineJoin: .round)
                    )
                    .padding(isLanded ? -6 : -12)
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

    private func run() async {
        if arrived == .noMatch { return onFinished() }
        if !reduceMotion {
            withAnimation(.linear(duration: stageSeconds * Double(steps.count))) { position = Self.spin }
        }
        for _ in steps {
            for _ in 0..<4 {
                if arrived == .noMatch { return onFinished() }
                Haptics.tick(0.35)
                try? await Task.sleep(nanoseconds: LaunchConfiguration.scanIdentifyingStageDelayNanoseconds / 4)
                if Task.isCancelled { return }
                if arrived == .noMatch { return onFinished() }
            }
            withAnimation(AppTheme.Motion.standard) {
                completedCount = WatchScanIdentifyProgress.advancing(completedCount: completedCount)
            }
        }
        while arrived == nil {
            if !reduceMotion {
                withAnimation(.linear(duration: 0.4)) {
                    position += Self.spin * CGFloat(0.4 / (stageSeconds * Double(steps.count)))
                }
            }
            Haptics.tick(0.2)
            try? await Task.sleep(for: .seconds(0.4))
            if Task.isCancelled { return }
        }
        if arrived == .noMatch { return onFinished() }
        let slot = Int(position.rounded(.up)) + Self.runway
        landing = slot
        let seconds = reduceMotion || LaunchConfiguration.isUITestMode ? 0.05 : 0.8
        withAnimation(.easeOut(duration: seconds)) { position = CGFloat(slot) }
        try? await Task.sleep(for: .seconds(seconds))
        if Task.isCancelled { return }
        Haptics.heavyImpact()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.press, reduceMotion: reduceMotion)) { isLanded = true }
        try? await Task.sleep(nanoseconds: LaunchConfiguration.scanMatchHoldNanoseconds)
        if !Task.isCancelled { onFinished() }
    }
}

/// Where the reel stops.
enum ReelOutcome: Equatable {
    case catalog(SampleWatchReference)
    case scanned(WatchPicture, photo: Data?)
    /// The person has to choose, or there is no answer. The reel never claims a find.
    case noMatch
}

/// Catalog watches passing a fixed center slot. `position` is the index in that slot.
private struct CatalogReel: View, Animatable {
    var position: CGFloat
    let landing: Int?
    let outcome: ReelOutcome?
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
                tile(index)
                    .scaleEffect(CGFloat(1) - 0.12 * distance)
                    .opacity(isMatched && distance > 0.5 ? 0.15 : Double(1 - 0.28 * distance))
                    .offset(x: offset * pitch)
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func tile(_ index: Int) -> some View {
        if index == landing, case .catalog(let sample) = outcome {
            CatalogWatchArtwork(sample: sample, size: 88)
        } else if index == landing, case .scanned(let picture, let photo) = outcome {
            WatchArtworkView(picture: picture, ownPhoto: photo, size: 88, presentation: .plain)
        } else if index == landing, case .noMatch = outcome {
            EmptyView()
        } else {
            CatalogWatchArtwork(sample: watches[index % watches.count], size: 88)
        }
    }

    private var visible: [Int] {
        (max(0, Int(position) - 3)...max(0, Int(position)) + 3).filter { abs(CGFloat($0) - position) < 3 }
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
