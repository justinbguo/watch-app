import SwiftUI
import UIKit

/// How the scan ended, once it has.
enum ScanLanding: Equatable {
    case found
    /// The person has to choose, or there is no answer. The marks never claim a find.
    case undecided
}

/// One page from the shutter to the price. The watch stays put while the words under it change.
struct ScanSceneView<Content: View, Footer: View>: View {
    let stage: AddWatchStage
    var photoData: Data?
    /// A watch picked by name has no photo.
    var sample: SampleWatchReference?
    var picture: WatchPicture?
    var watchName = ""
    /// `nil` until the scan answers.
    var landing: ScanLanding?
    /// True while a question waits for its answer.
    var isWaitingForPerson = false
    /// True when the price page also asks for the caseback, which needs the room.
    var asksForCaseback = false
    var onLanded: () -> Void
    var onClose: () -> Void
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    @State private var startedAt = Date()
    @State private var isComplete = false

    var body: some View {
        GeometryReader { proxy in
            let heroHeight = proxy.size.height * heroShare
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: AppTheme.Space.md) {
                        ScanHero(
                            height: heroHeight,
                            photoData: photoData,
                            sample: sample,
                            picture: picture,
                            marks: marks,
                            canOpen: stage == .found || stage == .price
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: heroHeight)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(watchName.isEmpty ? "Your watch" : watchName)
                        .accessibilityIdentifier("scan-result-watch")
                        words
                            .padding(.horizontal, AppTheme.Space.lg)
                            .padding(.bottom, AppTheme.Space.md)
                    }
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                VStack(spacing: AppTheme.Space.xs) { footer }
                    .padding(.horizontal, AppTheme.Space.lg)
                    .padding(.bottom, AppTheme.Space.sm)
            }
        }
        .environment(\.primaryButtonKind, .white)
        .overlay(alignment: .topTrailing) {
            CloseIconButton(accessibilityID: "add-watch-close", action: onClose)
                .padding(.horizontal, AppTheme.Space.md)
        }
        .background { WatchDetailStage().ignoresSafeArea() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "scan-scene-\(stage.rawValue)")
        }
        .task(id: landing) { await land() }
    }

    @ViewBuilder
    private var words: some View {
        if stage == .building {
            ScanStatusLine(startedAt: startedAt)
        } else {
            content
        }
    }

    /// Rows and prices need the room, so the watch steps back for them.
    private var heroShare: CGFloat {
        switch stage {
        case .question, .choose: AppTheme.ScanLens.compactShare
        case .price: asksForCaseback ? AppTheme.ScanLens.compactShare : AppTheme.ScanLens.priceShare
        default: AppTheme.ScanLens.heroShare
        }
    }

    private var marks: ScanMarks.Mode {
        switch stage {
        case .building: isComplete ? .complete : landing == .undecided ? .held : .running
        case .question: isWaitingForPerson ? .held : .running
        case .choose: .held
        default: .complete
        }
    }

    private func land() async {
        guard stage == .building, let landing else { return }
        guard landing == .found else { return onLanded() }
        // A picked watch answers at once. The marks still need a beat to be seen.
        let wait = LaunchConfiguration.scanMinimumSeconds - Date().timeIntervalSince(startedAt)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        if Task.isCancelled { return }
        isComplete = true
        try? await Task.sleep(for: .seconds(ScanSweep.closingSeconds))
        if Task.isCancelled { return }
        Haptics.heavyImpact()
        onLanded()
    }
}

/// The photo in a round lens. It opens into the whole watch when there is a clean picture of it.
private struct ScanHero: View {
    let height: CGFloat
    var photoData: Data?
    var sample: SampleWatchReference?
    var picture: WatchPicture?
    let marks: ScanMarks.Mode
    let canOpen: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var loaded: (key: String, image: UIImage)?

    private var ring: CGFloat { min(height * AppTheme.ScanLens.ringShare, AppTheme.ScanLens.largestRing) }
    private var lens: CGFloat { ring * AppTheme.ScanLens.lensShare }

    private var cutout: UIImage? {
        if let sample { return WatchCatalog.bundledArtworkID(for: sample).flatMap { UIImage(named: WatchArtworkAsset.catalogPrefix + $0) } }
        guard let picture else { return nil }
        if let loaded, loaded.key == picture.key { return loaded.image }
        return WatchArtworkView(picture: picture).stillImage
    }

    var body: some View {
        let cutout = cutout
        let isOpen = canOpen && cutout != nil
        ZStack {
            ScanMarks(mode: marks)
                .frame(width: ring, height: ring)
                .scaleEffect(isOpen && !reduceMotion ? 1.14 : 1)
                .opacity(isOpen ? 0 : 1)
            lensContent(cutout)
                .frame(width: lens, height: lens)
                .background(AppTheme.ScanPage.panel)
                .clipShape(Circle())
                .scaleEffect(isOpen && !reduceMotion ? 0.9 : 1)
                .opacity(isOpen ? 0 : 1)
            if let cutout, canOpen {
                Image(uiImage: cutout)
                    .resizable()
                    .scaledToFit()
                    .frame(height: height * AppTheme.ScanLens.watchShare)
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.18)))
            }
        }
        .frame(maxHeight: .infinity)
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.lensOpen, reduceMotion: reduceMotion), value: isOpen)
        .task(id: picture) {
            guard let key = picture?.key, let url = picture?.url, loaded?.key != key,
                  let image = await WatchPictureStore.shared.load(key: key, url: url) else { return }
            loaded = (key, image)
        }
    }

    @ViewBuilder
    private func lensContent(_ cutout: UIImage?) -> some View {
        if let image = photoData.flatMap({ PhotoCache.image(from: $0) }) {
            Image(uiImage: image).resizable().scaledToFill()
                .transition(.opacity)
        } else if let cutout {
            // Close enough that the dial fills the lens.
            Color.clear.overlay {
                Image(uiImage: cutout).resizable().scaledToFit().frame(height: lens * 1.9)
            }
        } else if let sample {
            CatalogWatchArtwork(sample: sample, size: lens * 0.5)
        }
    }
}

/// How many of the 60 minute marks are lit.
enum ScanSweep {
    static let count = 60
    /// The last marks wait for the answer, so a slow scan never looks finished.
    static let mostWhileWaiting = 56.0
    static let pace = 4.5
    static let closingSeconds = 0.45

    static func lit(after seconds: Double) -> Double {
        mostWhileWaiting * (1 - exp(-max(seconds, 0) / pace))
    }

    static func lit(after seconds: Double, closingFor closing: Double) -> Double {
        let start = lit(after: seconds)
        return start + (Double(count) - start) * min(max(closing / closingSeconds, 0), 1)
    }
}

/// Minute marks around the lens, lit in order like a sweeping second hand.
private struct ScanMarks: View {
    enum Mode { case running, held, complete }
    let mode: Mode

    /// Seconds swept before the last pause.
    @State private var banked = 0.0
    @State private var runningSince: Date?
    @State private var closingSince: Date?
    @State private var isSettled = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: runningSince == nil && (closingSince == nil || isSettled))) { context in
            let lit = lit(at: context.date)
            Canvas { canvas, size in draw(lit, in: canvas, size: size) }
        }
        .onChange(of: mode, initial: true) { _, mode in change(to: mode) }
        .task(id: closingSince) {
            guard closingSince != nil else { return }
            try? await Task.sleep(for: .seconds(ScanSweep.closingSeconds + 0.1))
            if !Task.isCancelled { isSettled = true }
        }
        .accessibilityHidden(true)
    }

    private func change(to mode: Mode) {
        let now = Date()
        if let runningSince { banked += now.timeIntervalSince(runningSince) }
        runningSince = mode == .running ? now : nil
        if mode == .complete { closingSince = closingSince ?? now } else { (closingSince, isSettled) = (nil, false) }
    }

    private func lit(at date: Date) -> Double {
        if isSettled { return Double(ScanSweep.count) }
        if let closingSince { return ScanSweep.lit(after: banked, closingFor: date.timeIntervalSince(closingSince)) }
        return ScanSweep.lit(after: banked + (runningSince.map { date.timeIntervalSince($0) } ?? 0))
    }

    private func draw(_ lit: Double, in canvas: GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2), outer = size.width / 2 - 1
        for index in 0..<ScanSweep.count {
            let angle = Double(index) / Double(ScanSweep.count) * 2 * .pi
            let inner = outer - size.width * (index % 5 == 0 ? 0.046 : 0.03)
            let direction = CGPoint(x: sin(angle), y: -cos(angle))
            var mark = Path()
            mark.move(to: CGPoint(x: center.x + direction.x * inner, y: center.y + direction.y * inner))
            mark.addLine(to: CGPoint(x: center.x + direction.x * outer, y: center.y + direction.y * outer))
            let style = StrokeStyle(lineWidth: 1.5, lineCap: .round)
            canvas.stroke(mark, with: .color(AppTheme.ScanPage.ink.opacity(0.2)), style: style)
            let glow = min(max(lit - Double(index), 0), 1)
            if glow > 0 { canvas.stroke(mark, with: .color(AppTheme.ScanPage.accent.opacity(glow)), style: style) }
        }
    }
}

/// The only words while a scan runs.
private struct ScanStatusLine: View {
    let startedAt: Date

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            Text(Self.words(after: context.date.timeIntervalSince(startedAt)))
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.ScanPage.dim)
                .contentTransition(.opacity)
                .accessibilityAddTraits([.isHeader, .updatesFrequently])
                .accessibilityIdentifier("building-title")
        }
    }

    static func words(after seconds: Double) -> String {
        switch seconds {
        case ..<4: "Reading the dial"
        case ..<9: "Finding the model"
        default: "Taking a closer look"
        }
    }
}

/// The maker and the model as one pair: same serif, same size, the maker quieter.
struct ScanWatchName: View {
    let brand: String
    let model: String

    var body: some View {
        VStack(spacing: 0) {
            if !brand.isEmpty {
                Text(brand)
                    .foregroundStyle(AppTheme.ScanPage.dim)
                    .lineLimit(1)
            }
            Text(model)
                .foregroundStyle(AppTheme.ScanPage.ink)
                .lineLimit(2)
        }
        .font(AppTheme.Typography.scanName)
        .tracking(AppTheme.Tracking.scanName)
        .minimumScaleFactor(0.6)
        .multilineTextAlignment(.center)
    }
}

/// The find: a name, and what we saw. The price has its own page.
struct ScanFoundDetails: View {
    let result: WatchScanResultModel

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            ScanWatchName(brand: result.brand, model: result.model)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(result.displayName)
                .accessibilityAddTraits([.isStaticText, .isHeader])
                .accessibilityIdentifier("scan-result-name")
            if !result.facts.isEmpty {
                Text(result.facts)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.ScanPage.ink)
            }
            if let fact = result.scan?.funFact, !fact.isEmpty {
                Text(fact)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.ScanPage.dim)
                    .accessibilityIdentifier("scan-result-fun-fact")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}
