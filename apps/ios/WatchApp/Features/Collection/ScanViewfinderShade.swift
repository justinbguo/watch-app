import SwiftUI

/// Even-odd fill leaves the dial frame clear and gently dims the surrounding preview.
struct ScanViewfinderShade: Shape {
    var cutout: CGRect
    var roundness: CGFloat = 0

    var animatableData: CGFloat {
        get { roundness }
        set { roundness = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if cutout.width > 0, cutout.height > 0 {
            let radius = ScanReticleShape.radius(in: cutout, roundness: roundness)
            path.addRoundedRect(in: cutout, cornerSize: CGSize(width: radius, height: radius), style: .circular)
        }
        return path
    }
}

/// One continuous geometry: the corner arcs grow while the gaps close into a circle.
struct ScanReticleShape: Shape {
    var roundness: CGFloat

    var animatableData: CGFloat {
        get { roundness }
        set { roundness = newValue }
    }

    static func radius(in rect: CGRect, roundness: CGFloat) -> CGFloat {
        let progress = min(1, max(0, roundness))
        let end = min(rect.width, rect.height) / 2
        let start = min(AppTheme.Layout.cameraReticleRadius, end)
        return start + (end - start) * progress
    }

    func path(in rect: CGRect) -> Path {
        let progress = min(1, max(0, roundness))
        let radius = Self.radius(in: rect, roundness: progress)
        let arm = min(rect.width, rect.height) * 0.12 * (1 - progress)
        // Cubic quarter-circle control distance, shared by all four corners.
        let control = radius * (1 - 0.5522847498)
        var path = Path()
        for (x, y, dx, dy) in [
            (rect.minX, rect.minY, 1.0, 1.0), (rect.maxX, rect.minY, -1.0, 1.0),
            (rect.maxX, rect.maxY, -1.0, -1.0), (rect.minX, rect.maxY, 1.0, -1.0)
        ] {
            path.move(to: CGPoint(x: x, y: y + dy * (radius + arm)))
            path.addLine(to: CGPoint(x: x, y: y + dy * radius))
            path.addCurve(
                to: CGPoint(x: x + dx * radius, y: y),
                control1: CGPoint(x: x, y: y + dy * control),
                control2: CGPoint(x: x + dx * control, y: y)
            )
            path.addLine(to: CGPoint(x: x + dx * (radius + arm), y: y))
        }
        return path
    }
}
