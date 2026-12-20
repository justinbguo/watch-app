import CoreGraphics
import Foundation
import SwiftUI

/// Full-bleed Robinhood-style portfolio line. No axes, no grid, no boxed chrome.
struct PortfolioChartView: View {
    let points: [PortfolioPoint]
    var height: CGFloat = AppTheme.Layout.portfolioChartHeight
    var isNegative: Bool = false
    @Binding var selectedPoint: PortfolioPoint?
    var accessibilityID: String = "portfolio-chart"

    @State private var lastHapticIndex: Int?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let mapped = mappedPoints(in: size)
            let stroke = isNegative ? AppTheme.Color.negative : AppTheme.Color.accent

            ZStack {
                if let baselineY = baselineY(in: size) {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: baselineY))
                        path.addLine(to: CGPoint(x: size.width, y: baselineY))
                    }
                    .stroke(
                        AppTheme.Color.textTertiary.opacity(0.55),
                        style: StrokeStyle(lineWidth: 1, dash: [2, 5])
                    )
                }

                if mapped.count > 1 {
                    areaPath(mapped, in: size)
                        .fill(
                            LinearGradient(
                                colors: [stroke.opacity(0.28), stroke.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    linePath(mapped)
                        .stroke(stroke, style: StrokeStyle(lineWidth: 2.25, lineCap: .round, lineJoin: .round))
                } else if let only = mapped.first {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: only.y))
                        path.addLine(to: CGPoint(x: size.width, y: only.y))
                    }
                    .stroke(stroke, style: StrokeStyle(lineWidth: 2.25, lineCap: .round, lineJoin: .round))
                }

                if let selected = selectedMappedPoint(in: mapped) {
                    Path { path in
                        path.move(to: CGPoint(x: selected.x, y: 0))
                        path.addLine(to: CGPoint(x: selected.x, y: size.height))
                    }
                    .stroke(AppTheme.Color.textSecondary.opacity(0.55), lineWidth: 1)

                    Circle()
                        .fill(AppTheme.Color.canvas)
                        .frame(width: 14, height: 14)
                        .overlay(
                            Circle()
                                .fill(stroke)
                                .frame(width: 8, height: 8)
                        )
                        .position(selected)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        updateSelection(x: value.location.x, width: size.width)
                    }
                    .onEnded { _ in
                        selectedPoint = nil
                        lastHapticIndex = nil
                    }
            )
        }
        .frame(height: height)
        .accessibilityIdentifier(accessibilityID)
        .accessibilityLabel("Portfolio value chart")
        .accessibilityHint("Drag across the chart to inspect a date")
    }

    private func mappedPoints(in size: CGSize) -> [CGPoint] {
        guard !points.isEmpty, size.width > 0, size.height > 0 else { return [] }
        let values = points.map(\.valueCents)
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 1
        let span = max(maxValue - minValue, 1)
        let verticalPad: CGFloat = 16
        let plotHeight = max(size.height - (verticalPad * 2), 1)

        return points.enumerated().map { index, point in
            let x: CGFloat
            if points.count == 1 {
                x = size.width
            } else {
                x = size.width * CGFloat(index) / CGFloat(points.count - 1)
            }
            let ratio = CGFloat(point.valueCents - minValue) / CGFloat(span)
            let y = verticalPad + ((1 - ratio) * plotHeight)
            return CGPoint(x: x, y: y)
        }
    }

    private func baselineY(in size: CGSize) -> CGFloat? {
        mappedPoints(in: size).first?.y
    }

    private func linePath(_ mapped: [CGPoint]) -> Path {
        Path { path in
            guard let first = mapped.first else { return }
            path.move(to: first)
            for point in mapped.dropFirst() {
                path.addLine(to: point)
            }
        }
    }

    private func areaPath(_ mapped: [CGPoint], in size: CGSize) -> Path {
        Path { path in
            guard let first = mapped.first, let last = mapped.last else { return }
            path.move(to: CGPoint(x: first.x, y: size.height))
            path.addLine(to: first)
            for point in mapped.dropFirst() {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: last.x, y: size.height))
            path.closeSubpath()
        }
    }

    private func selectedMappedPoint(in mapped: [CGPoint]) -> CGPoint? {
        guard let selectedPoint,
              let index = points.firstIndex(of: selectedPoint),
              mapped.indices.contains(index) else {
            return nil
        }
        return mapped[index]
    }

    private func updateSelection(x: CGFloat, width: CGFloat) {
        guard let index = PortfolioChartFormatting.index(atX: x, width: width, count: points.count) else {
            return
        }
        let point = points[index]
        if lastHapticIndex != index {
            Haptics.selection()
            lastHapticIndex = index
        }
        selectedPoint = point
    }
}

struct RangeSelector: View {
    @Binding var selection: PortfolioRange

    var body: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ForEach(PortfolioRange.allCases) { range in
                Button {
                    Haptics.selection()
                    selection = range
                } label: {
                    Text(range.rawValue)
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(selection == range ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
                        .background(selection == range ? AppTheme.Color.surface : Color.clear)
                        .clipShape(Capsule())
                        .overlay {
                            if selection == range {
                                Capsule()
                                    .stroke(AppTheme.Color.accent, lineWidth: 2)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(range.accessibilityIdentifier)
                .accessibilityAddTraits(selection == range ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Testable copy and math for the Collection portfolio header and scrubber.
enum PortfolioChartFormatting {
    static func rangeLabel(for range: PortfolioRange) -> String {
        switch range {
        case .oneMonth:
            return "Past month"
        case .threeMonths:
            return "Past 3 months"
        case .sixMonths:
            return "Past 6 months"
        case .oneYear:
            return "Past year"
        case .all:
            return "All time"
        }
    }

    static func scrubDateLabel(
        _ date: Date,
        calendar: Calendar = Calendar(identifier: .gregorian),
        locale: Locale = Locale(identifier: "en_US_POSIX")
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }

    static func baselineValueCents(in points: [PortfolioPoint]) -> Int {
        points.first?.valueCents ?? 0
    }

    static func displayedPoint(in points: [PortfolioPoint], selected: PortfolioPoint?) -> PortfolioPoint? {
        selected ?? points.last
    }

    static func displayedValueCents(
        in points: [PortfolioPoint],
        selected: PortfolioPoint?,
        fallbackCents: Int
    ) -> Int {
        displayedPoint(in: points, selected: selected)?.valueCents ?? fallbackCents
    }

    static func deltaCents(in points: [PortfolioPoint], selected: PortfolioPoint?) -> Int {
        guard let end = displayedPoint(in: points, selected: selected) else { return 0 }
        return end.valueCents - baselineValueCents(in: points)
    }

    static func deltaTenthsOfPercent(in points: [PortfolioPoint], selected: PortfolioPoint?) -> Int? {
        let start = baselineValueCents(in: points)
        guard start != 0 else { return nil }
        let end = displayedPoint(in: points, selected: selected)?.valueCents ?? start
        return CurrencyMath.gainLossTenthsOfPercent(valueCents: end, costCents: start)
    }

    static func isNegative(in points: [PortfolioPoint], selected: PortfolioPoint? = nil) -> Bool {
        deltaCents(in: points, selected: selected) < 0
    }

    /// `+$1,050 (+10.7%)` — integer cents and tenths of a percent.
    static func deltaLine(cents: Int, tenthsOfPercent: Int?) -> String {
        var parts = [CurrencyMath.formatSignedUSD(cents: cents)]
        if let tenthsOfPercent {
            parts.append("(\(CurrencyMath.formatPercent(tenthsOfPercent: tenthsOfPercent)))")
        }
        return parts.joined(separator: " ")
    }

    static func nearestIndex(to date: Date, in points: [PortfolioPoint]) -> Int? {
        guard !points.isEmpty else { return nil }
        var best = 0
        var bestDistance = abs(points[0].date.timeIntervalSince(date))
        for index in 1..<points.count {
            let distance = abs(points[index].date.timeIntervalSince(date))
            if distance < bestDistance {
                best = index
                bestDistance = distance
            }
        }
        return best
    }

    /// Maps a horizontal scrub location onto the nearest series index.
    static func index(atX x: CGFloat, width: CGFloat, count: Int) -> Int? {
        guard count > 0, width > 0 else { return nil }
        if count == 1 { return 0 }
        let clamped = min(max(x, 0), width)
        let ratio = clamped / width
        let raw = Int((ratio * CGFloat(count - 1)).rounded())
        return min(max(raw, 0), count - 1)
    }
}
