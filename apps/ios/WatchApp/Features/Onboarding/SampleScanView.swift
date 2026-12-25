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
    @State private var isSweeping = false
    @GestureState private var drag: CGFloat = 0

    var body: some View {
        OnboardingStagePage {
            VStack(spacing: AppTheme.Space.md) {
                viewfinder
                thumbnails
                    .opacity(isScanning ? 0 : 1)
            }
        } sheet: {
            OnboardingSheetHeader(
                title: isScanning ? OnboardingCopy.scanStages[stage] : OnboardingCopy.scanTitle,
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

    private var viewfinder: some View {
        StageWatch(sample: selected)
            .id(selected.id)
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            .offset(x: drag * 0.5)
            .overlay {
                GeometryReader { proxy in
                    let side = min(proxy.size.height, proxy.size.width - 2 * AppTheme.Space.lg)
                    ZStack {
                        ViewfinderCorners()
                            .stroke(
                                AppTheme.WatchStage.ink.opacity(isScanning ? 1 : 0.6),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                            )
                            .scaleEffect(isScanning ? 0.94 : 1)
                        if isScanning, !reduceMotion {
                            sweepLine.offset(y: (isSweeping ? 0.44 : -0.44) * side)
                        }
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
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

    private var sweepLine: some View {
        LinearGradient(
            colors: [AppTheme.Color.emerald.opacity(0), AppTheme.Color.emerald.opacity(0.5), AppTheme.Color.emerald.opacity(0)],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 64)
        .overlay { Rectangle().fill(AppTheme.WatchStage.ink).frame(height: 2) }
        .environment(\.colorScheme, .dark)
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

    /// Ticks get stronger as the match gets closer.
    private func scan() async {
        let ticks = 8
        let stages = OnboardingCopy.scanStages.count
        let interval = LaunchConfiguration.scanIdentifyingStageDelayNanoseconds / UInt64(ticks)
        withAnimation(.easeInOut(duration: 0.72).repeatForever(autoreverses: true)) { isSweeping = true }
        for tick in 0..<(ticks * stages) {
            if tick % ticks == 0 {
                withAnimation(AppTheme.Motion.quick) { stage = tick / ticks }
            }
            Haptics.tick(0.25 + 0.6 * Double(tick) / Double(ticks * stages))
            try? await Task.sleep(nanoseconds: interval)
            if Task.isCancelled { return }
        }
        Haptics.heavyImpact()
        onScanned()
    }
}

/// Four rounded corner brackets.
private struct ViewfinderCorners: Shape {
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
