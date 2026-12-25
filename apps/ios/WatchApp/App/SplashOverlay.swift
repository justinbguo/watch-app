import SwiftUI
import UIKit

/// Full-bleed `#006039` launch overlay with the Soft Tuck TimeBox cube.
/// The cube spins, bursts open, throws out the bundled watches, then sucks everything back in.
/// Reduce Motion keeps the still cube and a plain fade.
struct SplashOverlay<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible: Bool
    @State private var stillOpacity: Double = 1
    @State private var burstStart: Date?
    @State private var watches: [SplashWatch] = []

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
        _isVisible = State(initialValue: !LaunchConfiguration.isUITestMode)
    }

    var body: some View {
        ZStack {
            content

            if isVisible {
                TimelineView(.animation(paused: burstStart == nil)) { timeline in
                    let elapsed = elapsed(at: timeline.date)
                    SplashBurstView(elapsed: elapsed, watches: watches)
                        .opacity(stillOpacity)
                        .allowsHitTesting(elapsed < SplashBurst.fadeStart)
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            }
        }
        .task { await play() }
    }

    @MainActor
    private func play() async {
        guard isVisible else { return }
        if reduceMotion {
            await fadeStillLogo()
        } else {
            await spinAndBurst()
        }
        isVisible = false
    }

    @MainActor
    private func fadeStillLogo() async {
        try? await Task.sleep(nanoseconds: LaunchConfiguration.splashHoldNanoseconds)
        withAnimation(AppTheme.Motion.standard) {
            stillOpacity = 0
        }
        try? await Task.sleep(nanoseconds: 220_000_000)
    }

    /// Holds on the closed cube at `burstTime` if the watches are still decoding.
    private func elapsed(at date: Date) -> TimeInterval {
        guard let burstStart else { return 0 }
        let elapsed = max(0, date.timeIntervalSince(burstStart))
        return watches.isEmpty ? min(elapsed, SplashBurst.burstTime) : elapsed
    }

    @MainActor
    private func spinAndBurst() async {
        // The watches stay hidden until the burst, so they decode while the cube spins.
        async let decoded = SplashBurst.decodedWatches()
        let start = Date()
        burstStart = start
        let ready = await decoded
        let wait = SplashBurst.burstTime - Date().timeIntervalSince(start)
        if wait > 0 {
            watches = ready
            try? await Task.sleep(for: .seconds(wait))
        } else {
            // A slow decode resumes at the burst instead of skipping into it.
            burstStart = Date().addingTimeInterval(-SplashBurst.burstTime)
            watches = ready
        }
        Haptics.mediumImpact()
        try? await Task.sleep(for: .seconds(SplashBurst.closeTime - SplashBurst.burstTime))
        Haptics.mediumImpact()
        try? await Task.sleep(for: .seconds(SplashBurst.duration - SplashBurst.closeTime))
    }
}

/// One frame of the splash. At `elapsed == 0` it matches `UILaunchScreen` exactly.
private struct SplashBurstView: View {
    let elapsed: TimeInterval
    let watches: [SplashWatch]

    var body: some View {
        GeometryReader { proxy in
            let logo = SplashBurst.logo(at: elapsed)
            ZStack {
                Color("LaunchBackground")

                if elapsed >= SplashBurst.burstTime, elapsed < SplashBurst.closeTime {
                    ZStack {
                        ForEach(watches.indices, id: \.self) { index in
                            let pose = SplashBurst.watch(index, at: elapsed, in: proxy.size)
                            SplashWatchView(watch: watches[index], pose: pose)
                        }
                    }
                }

                ZStack {
                    ForEach(SplashCubeFace.allCases, id: \.self) { face in
                        let pose = SplashBurst.face(face, at: elapsed)
                        Image("LaunchLogo")
                            .resizable()
                            .scaledToFit()
                            .clipShape(face)
                            .rotation3DEffect(
                                .degrees(pose.flip),
                                axis: face.hinge,
                                anchor: face.center,
                                perspective: 0.6
                            )
                            .rotationEffect(.degrees(pose.roll), anchor: face.center)
                            .scaleEffect(pose.scale, anchor: face.center)
                            .offset(pose.offset)
                    }
                }
                .frame(width: AppTheme.Layout.splashLogo, height: AppTheme.Layout.splashLogo)
                // Mirror the back face so the cube never reads "BT" mid-spin.
                .scaleEffect(x: cos(logo.flip * .pi / 180) < 0 ? -1 : 1)
                .rotation3DEffect(.degrees(logo.flip), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .rotationEffect(.degrees(logo.roll))
                .scaleEffect(logo.scale)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .opacity(SplashBurst.overlayOpacity(at: elapsed))
        }
    }
}

/// A three-quarter view of one watch plus its prerendered shadow. Blurring 14 shadows per frame would drop frames.
struct SplashWatch {
    let image: UIImage
    let shadow: UIImage

    /// Fraction of the longer side.
    static let shadowPadding: CGFloat = 0.12

    init(image: UIImage) {
        self.image = image
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let longSide: CGFloat = 240
        let ratio = longSide / max(image.size.width, image.size.height)
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let padding = longSide * Self.shadowPadding
        let canvas = CGSize(width: size.width + padding * 2, height: size.height + padding * 2)
        shadow = UIGraphicsImageRenderer(size: canvas, format: format).image { context in
            // Draw off canvas so only the cast shadow lands in the image.
            context.cgContext.setShadow(
                offset: CGSize(width: canvas.width * 2, height: 0),
                blur: padding * 0.8,
                color: UIColor.black.cgColor
            )
            image.draw(in: CGRect(origin: CGPoint(x: padding - canvas.width * 2, y: padding), size: size))
        }
    }
}

private struct SplashWatchView: View {
    let watch: SplashWatch
    let pose: SplashBurst.Pose

    var body: some View {
        let side = SplashBurst.watchSize
        let shadowSide = side * (1 + SplashWatch.shadowPadding * 2)
        ZStack {
            Image(uiImage: watch.shadow)
                .resizable()
                .scaledToFit()
                .frame(width: shadowSide, height: shadowSide)
                .opacity(0.4)
                // Undo the roll so every shadow falls the same way.
                .offset(shadowOffset)
            Image(uiImage: watch.image)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
        }
        .rotation3DEffect(.degrees(pose.flip), axis: (x: 0.3, y: 1, z: 0), perspective: 0.6)
        .rotationEffect(.degrees(pose.roll))
        .scaleEffect(pose.scale)
        .rotationEffect(.radians(-pose.travelAngle))
        .scaleEffect(x: 1 + pose.stretch, y: 1 - pose.stretch * 0.5)
        .rotationEffect(.radians(pose.travelAngle))
        .offset(pose.offset)
    }

    private var shadowOffset: CGSize {
        let angle = -pose.roll * .pi / 180
        return CGSize(width: 5 * cos(angle) - 12 * sin(angle), height: 5 * sin(angle) + 12 * cos(angle))
    }
}

/// One face of the `LaunchLogo` cube. The cuts run inside the logo's transparent gaps,
/// so the three pieces rejoin with no visible seam.
enum SplashCubeFace: CaseIterable, Shape {
    case top, left, right

    func path(in rect: CGRect) -> Path {
        let corner = CGPoint(x: 0.509, y: 0.488)
        let leftSeam = CGPoint(x: 0, y: 0.2)
        let rightSeam = CGPoint(x: 1, y: 0.214)
        let bottomSeam = CGPoint(x: 0.509, y: 1)
        let points: [CGPoint]
        switch self {
        case .top:
            points = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), rightSeam, corner, leftSeam]
        case .left:
            points = [leftSeam, corner, bottomSeam, CGPoint(x: 0, y: 1)]
        case .right:
            points = [rightSeam, CGPoint(x: 1, y: 1), bottomSeam, corner]
        }
        return Path { path in
            path.addLines(points.map {
                CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
            })
            path.closeSubpath()
        }
    }

    var center: UnitPoint {
        switch self {
        case .top: UnitPoint(x: 0.49, y: 0.25)
        case .left: UnitPoint(x: 0.29, y: 0.62)
        case .right: UnitPoint(x: 0.72, y: 0.62)
        }
    }

    var hinge: (x: CGFloat, y: CGFloat, z: CGFloat) {
        switch self {
        case .top: (1, 0, 0)
        case .left, .right: (0.2, 1, 0)
        }
    }
}

/// Splash choreography as pure functions of elapsed seconds.
enum SplashBurst {
    struct Pose: Equatable {
        var offset: CGSize = .zero
        var flip: Double = 0
        var roll: Double = 0
        var scale: Double = 1
        /// Elongation along `travelAngle` (radians), driven by speed.
        var stretch: Double = 0
        var travelAngle: Double = 0
    }

    /// iOS crossfades `UILaunchScreen` into the app. Moving sooner shows two cubes.
    static let holdEnd: TimeInterval = 0.2
    static let windUpEnd: TimeInterval = 0.36
    static let spinEnd: TimeInterval = 0.82
    static let burstTime: TimeInterval = 1.0
    static let fullyOpen: TimeInterval = 1.65
    /// The spring lands near its rest pose early, so the watches stay readable for about 0.6 s.
    static let suckStart: TimeInterval = 1.75
    static let closeTime: TimeInterval = 2.3
    static let settleEnd: TimeInterval = 2.75
    /// The finished logo rests for 1.5 seconds after it settles.
    static let fadeStart: TimeInterval = 4.25
    static let duration: TimeInterval = 4.5
    /// Longer side of a watch at scale 1.
    static let watchSize: CGFloat = 120

    private static let windUpDegrees: Double = -30
    private static let spinDegrees: Double = 720
    private static let watchStagger: TimeInterval = 0.1

    /// Where a watch hangs at full spread, in points from the center of a 402 x 874 screen.
    struct Slot {
        let id: String
        let x: Double
        let y: Double
        let size: Double
        let roll: Double
    }

    /// Packed from the real watch outlines around the open cube: scattered, but nothing overlaps.
    /// Recheck for overlaps when an image, size, or roll changes.
    static let slots: [Slot] = [
        Slot(id: "tudor-black-bay-58", x: 2, y: -312, size: 122, roll: 21),
        Slot(id: "patek-nautilus-5711", x: 142, y: -304, size: 104, roll: -37),
        Slot(id: "ap-royal-oak-15500", x: -111, y: -295, size: 150, roll: -40),
        Slot(id: "breitling-navitimer", x: 0, y: -181, size: 118, roll: -55),
        Slot(id: "omega-speedmaster-professional", x: 121, y: -143, size: 172, roll: 15),
        Slot(id: "panerai-luminor", x: -122, y: -80, size: 138, roll: 65),
        Slot(id: "tag-heuer-monaco", x: 40, y: -3, size: 150, roll: 37),
        Slot(id: "cartier-santos-medium", x: 134, y: 142, size: 140, roll: 10),
        Slot(id: "rolex-submariner-124060", x: 22, y: 176, size: 132, roll: -25),
        Slot(id: "iwc-portugieser", x: -139, y: 183, size: 142, roll: -27),
        Slot(id: "grand-seiko-snowflake", x: -42, y: 256, size: 186, roll: -55),
        Slot(id: "casio-gshock-oak", x: 121, y: 283, size: 126, roll: -38),
        Slot(id: "seiko-skx007", x: -133, y: 347, size: 112, roll: 36),
        Slot(id: "jlc-reverso", x: 63, y: 361, size: 108, roll: -62)
    ]

    static func logo(at time: TimeInterval) -> Pose {
        if time >= closeTime {
            let settle = progress(time, from: closeTime, to: settleEnd)
            // The impact swells the cube, then it wobbles to rest.
            return Pose(scale: 1 + 0.34 * sin(settle * .pi * 4) * pow(1 - settle, 2.5))
        }
        let windUp = easeInOut(progress(time, from: holdEnd, to: windUpEnd))
        let spin = easeInOut(progress(time, from: windUpEnd, to: spinEnd))
        // The cube squeezes and rattles before it gives way.
        let strain = progress(time, from: spinEnd, to: burstTime)
        let release = easeOut(progress(time, from: burstTime, to: burstTime + 0.08))
        let rattle = time < burstTime ? sin(strain * .pi * 8) * 5 * strain : 0
        return Pose(
            flip: windUpDegrees * windUp + (spinDegrees - windUpDegrees) * spin,
            roll: rattle,
            scale: 1 - 0.1 * windUp + 0.22 * spin - 0.36 * easeInOut(strain) + 0.24 * release
        )
    }

    static func face(_ face: SplashCubeFace, at time: TimeInterval) -> Pose {
        let open = openness(at: time, launchDelay: 0, from: suckStart + 0.1, to: closeTime)
        switch face {
        case .top:
            return Pose(offset: CGSize(width: 6 * open, height: -56 * open), flip: 40 * open, roll: 16 * open)
        case .left:
            return Pose(offset: CGSize(width: -42 * open, height: 28 * open), flip: -35 * open, roll: -14 * open)
        case .right:
            return Pose(offset: CGSize(width: 42 * open, height: 28 * open), flip: 35 * open, roll: 14 * open)
        }
    }

    static func watch(_ index: Int, at time: TimeInterval, in size: CGSize) -> Pose {
        let step: TimeInterval = 1.0 / 120
        var pose = unstretchedWatch(index, at: time, in: size)
        let previous = unstretchedWatch(index, at: time - step, in: size).offset
        let dx = Double(pose.offset.width - previous.width)
        let dy = Double(pose.offset.height - previous.height)
        let speed = hypot(dx, dy) / step
        pose.stretch = min(speed / 9000, 0.3)
        pose.travelAngle = speed > 0 ? atan2(dy, dx) : 0
        return pose
    }

    private static func unstretchedWatch(_ index: Int, at time: TimeInterval, in size: CGSize) -> Pose {
        let slot = slots[index % slots.count]
        let lag = Double(index * 5 % 7) / 6
        let delay: TimeInterval = watchStagger * lag
        let suckEnd = closeTime - watchStagger + delay
        let open = openness(at: time, launchDelay: 0.07 * lag, from: suckStart + delay, to: suckEnd)
        let pull = easeIn(progress(time, from: suckStart + delay, to: suckEnd))
        let direction: Double = slot.roll < 0 ? -1 : 1
        let widthRatio = Double(size.width) / 402
        let heightRatio = Double(size.height) / 874
        let restX: Double = slot.x * widthRatio * open
        let restY: Double = slot.y * heightRatio * open
        // Watches curve outward either way, then all spiral the same way back in.
        let swirl: Double = pull > 0 ? 1.5 * pull : direction * 0.7 * (1 - open)
        let fullScale: Double = slot.size / Double(watchSize) * min(widthRatio, heightRatio)
        return Pose(
            offset: CGSize(
                width: restX * cos(swirl) - restY * sin(swirl),
                height: restX * sin(swirl) + restY * cos(swirl)
            ),
            // A full flip would expose the flat cutout, so the turn stays shallow.
            flip: direction * 40 * (1 - open),
            roll: slot.roll + direction * (pull > 0 ? 200 * pull : -150 * (1 - open)),
            scale: 0.2 + (fullScale - 0.2) * open
        )
    }

    /// 0 is packed inside the cube, 1 is at rest in the open. Overshoots 1 on the way out and before the pull.
    private static func openness(
        at time: TimeInterval,
        launchDelay: TimeInterval,
        from start: TimeInterval,
        to end: TimeInterval
    ) -> Double {
        let launch = burstTime + launchDelay
        let out = spring(max(0, time - launch), settlingIn: fullyOpen - launch)
        return out * (1 - backIn(progress(time, from: start, to: end)))
    }

    static func overlayOpacity(at time: TimeInterval) -> Double {
        1 - easeOut(progress(time, from: fadeStart, to: duration))
    }

    static func decodedWatches() async -> [SplashWatch] {
        await withTaskGroup(of: (Int, SplashWatch?).self) { group in
            for (index, slot) in slots.enumerated() {
                group.addTask {
                    guard let image = UIImage(named: "splash-\(slot.id)") else { return (index, nil) }
                    return (index, SplashWatch(image: await image.byPreparingForDisplay() ?? image))
                }
            }
            // Tasks finish in any order; each watch must keep its slot.
            var watches = [SplashWatch?](repeating: nil, count: slots.count)
            for await (index, watch) in group { watches[index] = watch }
            return watches.compactMap { $0 }
        }
    }

    private static func progress(_ time: TimeInterval, from start: TimeInterval, to end: TimeInterval) -> Double {
        min(max((time - start) / (end - start), 0), 1)
    }

    private static func easeIn(_ value: Double) -> Double {
        value * value * value
    }

    /// Damped spring from 0 to 1 that overshoots by about 15% and lands exactly on 1.
    private static func spring(_ time: TimeInterval, settlingIn duration: TimeInterval) -> Double {
        1 - exp(-8 * time) * cos(14 * time) * (1 - progress(time, from: 0, to: duration))
    }

    /// Stretches about 10% the wrong way, then snaps to 1 at full speed.
    private static func backIn(_ value: Double) -> Double {
        let tension = 1.7
        // Factored so it is exactly 1 at the end; the closed cube must have no residual offset.
        return value * value * (value - tension * (1 - value))
    }

    private static func easeOut(_ value: Double) -> Double {
        1 - pow(1 - value, 3)
    }

    private static func easeInOut(_ value: Double) -> Double {
        value * value * (3 - 2 * value)
    }
}
