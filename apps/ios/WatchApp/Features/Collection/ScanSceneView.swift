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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()
    @State private var isComplete = false

    var body: some View {
        GeometryReader { proxy in
            let heroHeight = proxy.size.height * heroShare
            VStack(spacing: 0) {
                GeometryReader { page in
                    ScrollView {
                        VStack(spacing: AppTheme.Space.lg) {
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
                                .id(stage)
                                .transition(wordsTransition)
                        }
                        .padding(.vertical, AppTheme.Space.sm)
                        // The watch and its words sit as one group in the middle of the room they have.
                        .frame(maxWidth: .infinity, minHeight: page.size.height)
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                }
                VStack(spacing: AppTheme.Space.xs) { footer }
                    .padding(.horizontal, AppTheme.Space.lg)
                    .padding(.top, AppTheme.Space.md)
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

    private var wordsTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 20)).animation(AppTheme.Motion.scanWords.delay(0.15)),
            // Gone before the next words rise, so two lines never overlap.
            removal: .opacity.animation(.easeOut(duration: 0.15))
        )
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
            // Mounted before it shows, so it travels with the lens instead of appearing where the lens will end up.
            if let cutout {
                Image(uiImage: cutout)
                    .resizable()
                    .scaledToFit()
                    .frame(height: height * AppTheme.ScanLens.watchShare)
                    .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
                    .modifier(ScanFloat(isActive: isOpen && !reduceMotion))
                    .scaleEffect(isOpen || reduceMotion ? 1 : 0.8)
                    .opacity(isOpen ? 1 : 0)
            }
        }
        .frame(maxHeight: .infinity)
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.lensOpen, reduceMotion: reduceMotion), value: isOpen)
        .onChange(of: cutout != nil) { _, hasCutout in
            // A picture that was ready before the landing already has the landing's thud.
            if hasCutout && canOpen { Haptics.mediumImpact() }
        }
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
                .modifier(ScanDrift(isActive: !reduceMotion))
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

/// A slow push in and out on the photo, like a loupe finding its focus.
private struct ScanDrift: ViewModifier {
    let isActive: Bool
    @State private var isClose = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isClose ? AppTheme.ScanLens.driftScale : 1)
            .onAppear {
                guard isActive else { return }
                withAnimation(AppTheme.Motion.scanDrift.repeatForever(autoreverses: true)) { isClose = true }
            }
    }
}

/// The open watch hovers and turns a few degrees each way.
private struct ScanFloat: ViewModifier {
    let isActive: Bool
    /// -1 to 1. Starts at rest, so the watch never jumps when it opens.
    @State private var pose = 0.0

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(pose * AppTheme.ScanLens.floatTilt), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .offset(y: pose * AppTheme.ScanLens.floatRise)
            .task(id: isActive) {
                guard isActive else { return pose = 0 }
                withAnimation(AppTheme.Motion.scanFloat) { pose = -1 }
                try? await Task.sleep(for: .seconds(AppTheme.Motion.scanFloatSeconds))
                if Task.isCancelled { return }
                withAnimation(AppTheme.Motion.scanFloat.repeatForever(autoreverses: true)) { pose = 1 }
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
        .task(id: mode) { await tick() }
        .task(id: closingSince) {
            guard closingSince != nil else { return }
            try? await Task.sleep(for: .seconds(ScanSweep.closingSeconds + 0.1))
            if !Task.isCancelled { isSettled = true }
        }
        .accessibilityHidden(true)
    }

    /// One soft click per mark and a firmer one on each fifth, so the hand feels the scan slow down and then close.
    private func tick() async {
        guard mode != .held, Haptics.isEnabled else { return }
        var passed = Int(lit(at: Date()))
        while !Task.isCancelled, !isSettled, passed < ScanSweep.count {
            try? await Task.sleep(for: .milliseconds(30))
            let now = Int(lit(at: Date()))
            guard now > passed else { continue }
            let isFifth = now / 5 > passed / 5
            passed = now
            Haptics.tick(mode == .complete ? 0.7 : isFifth ? 0.6 : 0.3)
        }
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

/// The only words while a scan runs. Each line lifts away as the next one rises into its place.
private struct ScanStatusLine: View {
    let startedAt: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0

    private static let steps: [(after: Double, words: String)] = [
        (0, "Reading the dial"), (4, "Finding the model"), (9, "Taking a closer look")
    ]

    var body: some View {
        ZStack {
            ScanWorkingText(Self.steps[step].words)
                .id(step)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .modifier(active: SoftShift(y: 18, blur: 6, opacity: 0), identity: SoftShift())
                        .animation(AppTheme.Motion.scanWords.delay(0.22)),
                    removal: .modifier(active: SoftShift(y: -18, blur: 6, opacity: 0), identity: SoftShift())
                        .animation(.easeIn(duration: 0.25))
                ))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.steps[step].words)
        .accessibilityAddTraits([.isStaticText, .isHeader, .updatesFrequently])
        .accessibilityIdentifier("building-title")
        .task {
            for next in Self.steps.indices.dropFirst() {
                let wait = Self.steps[next].after - Date().timeIntervalSince(startedAt)
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if Task.isCancelled { return }
                withAnimation(AppTheme.Motion.scanWords) { step = next }
            }
        }
    }
}

private struct SoftShift: ViewModifier {
    var y: CGFloat = 0
    var blur: CGFloat = 0
    var opacity: Double = 1

    func body(content: Content) -> some View {
        content.offset(y: y).blur(radius: blur).opacity(opacity)
    }
}

/// Words with three dots that breathe in turn. The dots always keep their room, so the words never shift.
struct ScanWorkingText: View {
    let text: String

    init(_ text: String) { self.text = text }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 0) {
                Text(text)
                ForEach(0..<3, id: \.self) { dot in
                    Text(".").opacity(reduceMotion ? 1 : Self.opacity(of: dot, at: time))
                }
            }
        }
        .font(AppTheme.Typography.scanStatus)
        .tracking(AppTheme.Tracking.headline)
        .foregroundStyle(AppTheme.ScanPage.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }

    static func opacity(of dot: Int, at time: Double) -> Double {
        0.6 + 0.4 * sin((time / 1.4 - Double(dot) * 0.18) * 2 * .pi)
    }
}

/// The maker and the model as one pair: same serif, size, and color.
struct ScanWatchName: View {
    let brand: String
    let model: String

    var body: some View {
        VStack(spacing: -AppTheme.Space.xs) {
            if !brand.isEmpty {
                Text(brand)
                    .lineLimit(1)
            }
            Text(model)
                .lineLimit(2)
        }
        .font(AppTheme.Typography.scanName)
        .tracking(AppTheme.Tracking.scanName)
        .foregroundStyle(AppTheme.ScanPage.ink)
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
