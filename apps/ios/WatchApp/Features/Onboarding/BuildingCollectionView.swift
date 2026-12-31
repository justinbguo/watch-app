import SwiftUI
import UIKit

/// Add Watch identifying stage. The photo gets read while the catalog spins past, then the reel stops on the match.
struct BuildingCollectionView: View {
    var sample: SampleWatchReference?
    var photoData: Data?
    /// `nil` until the scan answers. The reel keeps moving until then.
    var outcome: ReelOutcome?
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var completedCount = 0
    @State private var isLanded = false
    /// Set once the first steps are done and the answer is in. The reel then slows down and stops on it.
    @State private var landing: UIImage?
    /// `run` outlives the view value it started with, so it reads the outcome from here.
    @State private var arrived: ReelOutcome?
    @State private var reel: [UIImage] = []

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
            WatchReel(images: reel, landing: landing, isMatched: isLanded, isStill: reduceMotion || LaunchConfiguration.shortensScan, onStop: land)
                .frame(height: AppTheme.Layout.scanReelSlot)
            VStack(spacing: AppTheme.Space.md) {
                Text(headline)
                    .font(AppTheme.Typography.stepTitle)
                    .tracking(AppTheme.Tracking.stepTitle)
                    .foregroundStyle(AppTheme.ScanPage.ink)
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
        .background { ScanPageBackground().ignoresSafeArea() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "building-collection")
        }
        .onChange(of: outcome, initial: true) { _, new in arrived = new }
        .task { reel = await ReelImages.load() }
        .task { await run() }
        .task(id: isLanded) {
            guard isLanded else { return }
            try? await Task.sleep(nanoseconds: LaunchConfiguration.scanMatchHoldNanoseconds)
            if !Task.isCancelled { onFinished() }
        }
    }

    private var frame: some View {
        let side = AppTheme.Layout.scanIdentifyFrame
        return WatchScanHeroArtwork(sample: sample, photoData: photoData, size: side)
            .frame(width: side, height: side)
            .overlay { if !isLanded { ScanDots(isStill: reduceMotion) } }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous))
            .overlay {
                ViewfinderCorners()
                    .stroke(
                        isLanded ? AppTheme.Color.emerald : AppTheme.ScanPage.ink,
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
                    .fill(AppTheme.ScanPage.ink.opacity(0.2))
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
        for _ in steps {
            if arrived == .noMatch { return onFinished() }
            try? await Task.sleep(nanoseconds: LaunchConfiguration.scanIdentifyingStageDelayNanoseconds)
            if Task.isCancelled { return }
            withAnimation(AppTheme.Motion.standard) {
                completedCount = WatchScanIdentifyProgress.advancing(completedCount: completedCount)
            }
        }
        while arrived == nil {
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled { return }
        }
        guard let image = await arrived?.image() else { return onFinished() }
        if Task.isCancelled { return }
        landing = image
    }

    private func land() {
        Haptics.heavyImpact()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.press, reduceMotion: reduceMotion)) { isLanded = true }
    }
}

/// Where the reel stops.
enum ReelOutcome: Equatable {
    case catalog(SampleWatchReference)
    case scanned(WatchPicture, photo: Data?)
    /// The person has to choose, or there is no answer. The reel never claims a find.
    case noMatch

    /// The answer as one picture for the reel. `nil` when there is nothing to stop on.
    @MainActor
    func image() async -> UIImage? {
        let source: UIImage?
        var isPhoto = false
        switch self {
        case .catalog(let sample):
            let name = WatchCatalog.bundledArtworkID(for: sample).map { WatchArtworkAsset.catalogPrefix + $0 }
                ?? WatchmakerBrand.logoAssetName(forWatchBrand: sample.brand)
            source = name.flatMap { UIImage(named: $0) }
        case .scanned(let picture, let photo):
            let artwork = WatchArtworkView(picture: picture, ownPhoto: photo)
            source = artwork.stillImage
            isPhoto = artwork.showsOwnPhoto
        case .noMatch: return nil
        }
        return await ReelImages.tile(source ?? UIImage(systemName: "watch.analog"), isPhoto: isPhoto)
    }
}

/// Bundled watches shrunk to reel size once, off the main thread. The originals are about 1,000 px tall.
private enum ReelImages {
    static let scale: CGFloat = 3

    static func load() async -> [UIImage] {
        await Task.detached(priority: .userInitiated) {
            WatchArtworkAsset.bundledCatalogAssetNames.shuffled().prefix(14).compactMap { name in
                UIImage(named: name).flatMap { draw($0, isPhoto: false) }
            }
        }.value
    }

    static func tile(_ image: UIImage?, isPhoto: Bool) async -> UIImage? {
        guard let image else { return nil }
        return await Task.detached(priority: .userInitiated) { draw(image, isPhoto: isPhoto) }.value
    }

    /// Cutouts fit inside the tile. A photo fills it with rounded corners.
    private static func draw(_ image: UIImage, isPhoto: Bool) -> UIImage? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let side = AppTheme.Layout.scanReelWatch
        let ratios = [side / image.size.width, side / image.size.height]
        let ratio = (isPhoto ? ratios.max() : ratios.min()) ?? 1
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            if isPhoto {
                UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: side, height: side), cornerRadius: AppTheme.Radius.sm).addClip()
            }
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
        }
    }
}

/// Watches passing a fixed center slot. One clock moves finished pictures, so the speed never breaks
/// while a scan takes its time, and no SwiftUI view redraws per frame.
private struct WatchReel: UIViewRepresentable {
    let images: [UIImage]
    let landing: UIImage?
    let isMatched: Bool
    let isStill: Bool
    var onStop: () -> Void

    func makeUIView(context: Context) -> ReelView { ReelView() }

    func updateUIView(_ view: ReelView, context: Context) {
        view.onStop = onStop
        view.isStill = isStill
        view.images = images
        view.isMatched = isMatched
        if let landing { view.land(on: landing) }
    }

    static func dismantleUIView(_ view: ReelView, coordinator: ()) { view.stop() }
}

private final class ReelView: UIView {
    var onStop: () -> Void = {}
    var isStill = false {
        didSet {
            guard isStill != oldValue else { return }
            if isStill {
                stop()
                draw()
            } else if window != nil, link == nil {
                startLink()
            }
        }
    }
    var images: [UIImage] = [] { didSet { if images.count != oldValue.count { draw() } } }
    var isMatched = false { didSet { if isMatched != oldValue { fadeNeighbors() } } }

    private var motion = ReelMotion()
    private var landing: UIImage?
    private var link: CADisplayLink?
    private var startedAt: CFTimeInterval?
    private var passed = 0
    /// One layer per slot on screen, reused as slots leave.
    private let slots = (0..<7).map { _ in CALayer() }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isAccessibilityElement = false
        for slot in slots {
            slot.contentsGravity = .resizeAspect
            slot.bounds.size = CGSize(width: AppTheme.Layout.scanReelWatch, height: AppTheme.Layout.scanReelWatch)
            layer.addSublayer(slot)
        }
    }

    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        if isStill {
            draw()
        } else if link == nil {
            startLink()
        }
    }

    private func startLink() {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        draw()
    }

    func land(on image: UIImage) {
        guard landing == nil else { return }
        landing = image
        motion.land(at: elapsed, isStill: isStill)
        if isStill {
            stop()
            draw()
            // `land` runs inside `updateUIView`; defer `onStop` so SwiftUI accepts the state update.
            DispatchQueue.main.async { [weak self] in
                self?.onStop()
            }
        }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    private var elapsed: Double {
        guard !isStill, let startedAt else { return 0 }
        return CACurrentMediaTime() - startedAt
    }

    @objc private func tick() {
        if startedAt == nil { startedAt = CACurrentMediaTime() }
        draw()
        let position = motion.position(at: elapsed)
        if Int(position.rounded()) != passed {
            passed = Int(position.rounded())
            Haptics.tick(0.25)
        }
        if motion.hasStopped(at: elapsed) {
            stop()
            onStop()
        }
    }

    private func draw() {
        guard !images.isEmpty || landing != nil else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let position = motion.position(at: elapsed)
        let center = Int(position.rounded())
        for index in (center - 3)...(center + 3) {
            let slot = slots[((index % slots.count) + slots.count) % slots.count]
            let offset = Double(index) - position
            let distance = min(abs(offset), 3)
            slot.contents = picture(at: index)?.cgImage
            slot.position = CGPoint(x: bounds.midX + offset * AppTheme.Layout.scanReelPitch, y: bounds.midY)
            slot.transform = CATransform3DMakeScale(1 - 0.12 * distance, 1 - 0.12 * distance, 1)
            let baseOpacity = Float(max(0, 1 - 0.28 * distance))
            slot.opacity = isMatched && index != motion.landingSlot ? 0.15 : baseOpacity
        }
        CATransaction.commit()
    }

    private func picture(at index: Int) -> UIImage? {
        if index == motion.landingSlot { return landing }
        guard !images.isEmpty else { return nil }
        return images[((index % images.count) + images.count) % images.count]
    }

    private func fadeNeighbors() {
        guard isMatched, let landingSlot = motion.landingSlot else { return }
        for (index, slot) in slots.enumerated() where index != landingSlot % slots.count { slot.opacity = 0.15 }
    }
}

/// Where the reel is at a given second: a steady speed, then a slowdown that starts at that same speed.
struct ReelMotion {
    /// Slots per second.
    static let speed = 6.0
    /// Slots between the answer and the middle, so its picture is still off screen when it is set.
    static let runway = 4

    private(set) var landingSlot: Int?
    private var landedAt = 0.0
    private var slowdown = 0.0

    mutating func land(at time: Double, isStill: Bool = false) {
        guard landingSlot == nil else { return }
        let from = position(at: time)
        let slot = Int(from.rounded(.up)) + Self.runway
        landedAt = time
        // An even slowdown from full speed to zero covers half the distance full speed would.
        slowdown = isStill ? 0 : 2 * (Double(slot) - from) / Self.speed
        landingSlot = slot
    }

    func position(at time: Double) -> Double {
        guard let landingSlot else { return time * Self.speed }
        guard !hasStopped(at: time) else { return Double(landingSlot) }
        let since = time - landedAt
        return time * Self.speed - Self.speed * since * since / (2 * slowdown)
    }

    func hasStopped(at time: Double) -> Bool { landingSlot != nil && time - landedAt >= slowdown }
}

/// A grid of points with a diagonal wave of light. Core Animation runs the wave, so a busy app cannot stall it.
private struct ScanDots: UIViewRepresentable {
    let isStill: Bool

    func makeUIView(context: Context) -> ScanDotsView { ScanDotsView(isStill: isStill) }
    func updateUIView(_ view: ScanDotsView, context: Context) {}
}

private final class ScanDotsView: UIView {
    private let isStill: Bool
    private let dim = CALayer()
    private let bright = CALayer()
    private let wave = CAGradientLayer()

    init(isStill: Bool) {
        self.isStill = isStill
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        dim.opacity = 0.14
        wave.startPoint = .zero
        wave.endPoint = CGPoint(x: 1, y: 1)
        wave.colors = [UIColor.clear, UIColor.white, UIColor.clear].map(\.cgColor)
        wave.locations = [-0.4, -0.2, 0]
        bright.mask = wave
        layer.addSublayer(dim)
        layer.addSublayer(bright)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, dim.bounds.size != bounds.size else { return }
        for layer in [dim, bright, wave] { layer.frame = bounds }
        dim.contents = grid(radius: 1.1)
        bright.contents = grid(radius: 2.2)
        startWave()
    }

    /// Core Animation drops animations when the view leaves the window.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startWave() }
    }

    private func startWave() {
        guard !isStill else { return }
        let sweep = CABasicAnimation(keyPath: "locations")
        sweep.fromValue = [-0.4, -0.2, 0]
        sweep.toValue = [1, 1.2, 1.4]
        sweep.duration = 1.6
        sweep.repeatCount = .infinity
        wave.add(sweep, forKey: "sweep")
    }

    private func grid(radius: CGFloat) -> CGImage? {
        let step: CGFloat = 16
        return UIGraphicsImageRenderer(bounds: bounds).image { context in
            UIColor(AppTheme.StageTag.highlight).setFill()
            for x in stride(from: step / 2, to: bounds.width, by: step) {
                for y in stride(from: step / 2, to: bounds.height, by: step) {
                    context.cgContext.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                }
            }
        }.cgImage
    }
}
