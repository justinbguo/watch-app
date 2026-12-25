import SwiftUI

/// Hands-on demo: pick a sample watch, scan it, and see what the app returns.
struct SampleScanView: View {
    let selected: SampleWatchReference
    var onSelect: (SampleWatchReference) -> Void
    var onScanned: () -> Void

    static let samples = [
        SampleWatchCatalog.rolexSubmariner,
        SampleWatchCatalog.omegaSpeedmaster,
        SampleWatchCatalog.cartierSantos,
        SampleWatchCatalog.patekNautilus
    ]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isScanning = false
    @State private var stage = 0
    /// 0 at the top of the watch, 1 at the bottom.
    @State private var sweep: CGFloat = 0
    @State private var isMatched = false
    @GestureState private var drag: CGFloat = 0

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.md) {
                viewfinder
                ZStack {
                    thumbnails.opacity(isScanning ? 0 : 1)
                    if isScanning { facts }
                }
            }
        } sheet: {
            OnboardingSheetHeader(
                title: headline,
                subtitle: isScanning ? selected.displayName : OnboardingCopy.scanSubtitle,
                titleID: "scan-title"
            )
            .contentTransition(.opacity)
        } footer: {
            PrimaryButton(
                title: OnboardingCopy.scanAction,
                systemImage: "viewfinder",
                accessibilityID: "scan-start",
                isLoading: isScanning
            ) {
                isScanning = true
            }
        }
        // Leaving the screen cancels the scan.
        .task(id: isScanning) {
            if isScanning { await scan() }
        }
    }

    private var headline: String {
        if isMatched { return OnboardingCopy.scanMatched }
        return isScanning ? OnboardingCopy.scanStages[stage] : OnboardingCopy.scanTitle
    }

    private var viewfinder: some View {
        StageWatch(sample: selected)
            .saturation(isScanning ? 0 : 1)
            .brightness(isScanning ? -0.3 : 0)
            .overlay {
                if isScanning {
                    StageWatch(sample: selected)
                        .mask(alignment: .top) {
                            Rectangle().scaleEffect(y: reduceMotion ? 1 : sweep, anchor: .top)
                        }
                }
            }
            .id(selected.id)
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            .offset(x: drag * 0.5)
            .overlay {
                GeometryReader { proxy in
                    let side = min(proxy.size.height, proxy.size.width - 2 * AppTheme.Space.lg)
                    ZStack {
                        ViewfinderCorners()
                            .stroke(
                                isMatched ? AppTheme.Color.emerald : AppTheme.WatchStage.ink.opacity(isScanning ? 1 : 0.6),
                                style: StrokeStyle(lineWidth: isMatched ? 4 : 3, lineCap: .round, lineJoin: .round)
                            )
                            .scaleEffect(isMatched ? 0.96 : isScanning ? 1.02 : 1)
                        if isScanning, !isMatched, !reduceMotion {
                            sweepLine.offset(y: (sweep - 0.5) * proxy.size.height)
                        }
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .environment(\.colorScheme, .dark)
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 16)
                    .updating($drag) { value, state, _ in
                        if !isScanning { state = value.translation.width }
                    }
                    .onEnded { value in
                        guard abs(value.translation.width) > 48 else { return }
                        step(value.translation.width < 0 ? 1 : -1)
                    }
            )
            .animation(AppTheme.Motion.snappy, value: drag == 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(selected.displayName)
            .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }

    /// A thin bright line with its glow trailing above it.
    private var sweepLine: some View {
        Capsule()
            .fill(AppTheme.WatchStage.ink)
            .frame(height: 2)
            .shadow(color: AppTheme.Color.emerald, radius: 8)
            .background(alignment: .bottom) {
                LinearGradient(
                    colors: [AppTheme.Color.emerald.opacity(0), AppTheme.Color.emerald.opacity(0.35)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 72)
            }
            .mask {
                LinearGradient(
                    stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                            .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 160)
            }
    }

    /// What the scan has read so far. The row sits under the frame, so no tag crosses its corners.
    private var facts: some View {
        HStack(spacing: AppTheme.Space.xs) {
            fact("Reference", selected.referenceNumber, stage: 0)
            fact("Case", selected.caseSize, stage: 1)
            fact("Movement", selected.movement, stage: 2)
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .accessibilityHidden(true)
    }

    private func fact(_ label: String, _ value: String, stage factStage: Int) -> some View {
        let isRead = isMatched || stage > factStage
        return VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(AppTheme.Typography.caption)
                .opacity(0.7)
            Text(value)
                .font(AppTheme.Typography.mono(size: 13, weight: .bold))
                .tracking(AppTheme.Tracking.numeric)
                .minimumScaleFactor(0.6)
        }
        .lineLimit(1)
        .foregroundStyle(AppTheme.StageTag.ink)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .background(AppTheme.StageTag.fill, in: RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
        .scaleEffect(isRead || reduceMotion ? 1 : 0.9)
        .offset(y: isRead || reduceMotion ? 0 : 10)
        .opacity(isRead ? 1 : 0)
    }

    private var thumbnails: some View {
        HStack(spacing: AppTheme.Space.sm) {
            ForEach(Self.samples) { sample in
                let isSelected = sample.id == selected.id
                Button {
                    pick(sample)
                } label: {
                    CatalogWatchArtwork(sample: sample, size: 48)
                        .padding(AppTheme.Space.xxs)
                        .background(
                            AppTheme.WatchStage.ink.opacity(isSelected ? 0.2 : 0.06),
                            in: RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        )
                        .opacity(isSelected ? 1 : 0.65)
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel(sample.displayName)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("scan-sample-\(sample.id)")
            }
        }
        .disabled(isScanning)
    }

    private func step(_ offset: Int) {
        guard let index = Self.samples.firstIndex(where: { $0.id == selected.id }) else { return }
        pick(Self.samples[(index + offset + Self.samples.count) % Self.samples.count])
    }

    private func pick(_ sample: SampleWatchReference) {
        guard !isScanning, sample.id != selected.id else { return }
        Haptics.selection()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            onSelect(sample)
        }
    }

    /// One pass down the watch. Ticks get stronger as the match gets closer.
    private func scan() async {
        let ticks = 8
        let stages = OnboardingCopy.scanStages.count
        let interval = LaunchConfiguration.scanIdentifyingStageDelayNanoseconds / UInt64(ticks)
        let duration = Double(interval) * Double(ticks * stages) / 1_000_000_000
        withAnimation(.easeInOut(duration: duration)) { sweep = 1 }
        for tick in 0..<(ticks * stages) {
            if tick % ticks == 0 {
                withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
                    stage = tick / ticks
                }
            }
            Haptics.tick(0.25 + 0.6 * Double(tick) / Double(ticks * stages))
            try? await Task.sleep(nanoseconds: interval)
            if Task.isCancelled { return }
        }
        Haptics.heavyImpact()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) { isMatched = true }
        try? await Task.sleep(nanoseconds: LaunchConfiguration.scanMatchHoldNanoseconds)
        if !Task.isCancelled { onScanned() }
    }
}

/// Four rounded corner brackets.
struct ViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm = min(rect.width, rect.height) * 0.12
        let radius = AppTheme.Layout.cameraReticleRadius
        var path = Path()
        for (x, y, dx, dy) in [
            (rect.minX, rect.minY, 1.0, 1.0), (rect.maxX, rect.minY, -1.0, 1.0),
            (rect.maxX, rect.maxY, -1.0, -1.0), (rect.minX, rect.maxY, 1.0, -1.0)
        ] {
            path.move(to: CGPoint(x: x, y: y + dy * (radius + arm)))
            path.addLine(to: CGPoint(x: x, y: y + dy * radius))
            path.addQuadCurve(to: CGPoint(x: x + dx * radius, y: y), control: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + dx * (radius + arm), y: y))
        }
        return path
    }
}
