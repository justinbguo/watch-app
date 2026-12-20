import SwiftUI

struct SparklineView: View {
    let values: [Int]
    var lineColor: Color = Tokens.Color.accent

    var body: some View {
        GeometryReader { proxy in
            let points = normalizedPoints(in: proxy.size)
            Path { path in
                guard let first = points.first, let last = points.last else { return }
                path.move(to: CGPoint(x: first.x, y: proxy.size.height))
                path.addLine(to: first)
                for point in points.dropFirst() {
                    path.addLine(to: point)
                }
                path.addLine(to: CGPoint(x: last.x, y: proxy.size.height))
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    colors: [lineColor.opacity(0.22), lineColor.opacity(0.02)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Path { path in
                guard let first = points.first else { return }
                path.move(to: first)
                for point in points.dropFirst() {
                    path.addLine(to: point)
                }
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
        }
        .accessibilityLabel("Twelve month value trend")
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 1
        let span = max(maxValue - minValue, 1)
        return values.enumerated().map { index, value in
            let x = size.width * CGFloat(index) / CGFloat(values.count - 1)
            let yRatio = CGFloat(value - minValue) / CGFloat(span)
            let y = size.height - (yRatio * size.height)
            return CGPoint(x: x, y: y)
        }
    }
}
