import Charts
import SwiftUI

struct PortfolioChartView: View {
    let points: [PortfolioPoint]
    var height: CGFloat = 168
    var accessibilityID: String = "portfolio-chart"

    @State private var selectedDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xs) {
            if let selected = selectedPoint {
                HStack {
                    Text(selected.date, format: Date.FormatStyle().month(.abbreviated).day().year())
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                    Spacer()
                    MoneyText(cents: selected.valueCents, font: Tokens.Typography.moneyCaption)
                }
                .accessibilityIdentifier("portfolio-chart-selection")
            }

            Chart {
                ForEach(points) { point in
                    AreaMark(
                        x: .value("Date", point.date),
                        y: .value("Value", point.valueCents)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Tokens.Color.accent.opacity(0.22), Tokens.Color.accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Value", point.valueCents)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Tokens.Color.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                }

                if let selected = selectedPoint {
                    RuleMark(x: .value("Date", selected.date))
                        .foregroundStyle(Tokens.Color.textSecondary.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    PointMark(
                        x: .value("Date", selected.date),
                        y: .value("Value", selected.valueCents)
                    )
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .symbolSize(48)
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(Tokens.Color.stroke)
                    AxisValueLabel(format: Date.FormatStyle().month(.abbreviated))
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(Tokens.Color.stroke)
                    AxisValueLabel {
                        if let cents = value.as(Int.self) {
                            Text(CurrencyMath.formatUSD(cents: cents))
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                    }
                }
            }
            .chartYScale(domain: yDomain)
            .chartPlotStyle { plot in
                plot.padding(.trailing, 8)
            }
            .chartXSelection(value: $selectedDate)
            .frame(height: height)
            .accessibilityIdentifier(accessibilityID)
            .accessibilityLabel("Portfolio value chart")
        }
    }

    private var selectedPoint: PortfolioPoint? {
        guard let selectedDate else { return nil }
        return PortfolioAggregator.nearestPoint(to: selectedDate, in: points)
    }

    private var yDomain: ClosedRange<Int> {
        let values = points.map(\.valueCents)
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 1
        let span = max(maxValue - minValue, max(maxValue / 20, 10_000))
        let pad = max(span / 8, 5_000)
        let lower = max(0, minValue - pad)
        let upper = maxValue + pad
        return lower...max(upper, lower + 1)
    }
}

struct RangeSelector: View {
    @Binding var selection: PortfolioRange

    var body: some View {
        HStack(spacing: Tokens.Space.xs) {
            ForEach(PortfolioRange.allCases) { range in
                Button {
                    Haptics.selection()
                    selection = range
                } label: {
                    Text(range.rawValue)
                        .font(Tokens.Typography.captionEmphasis)
                        .foregroundStyle(selection == range ? Tokens.Color.buttonLabel : Tokens.Color.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                        .background(selection == range ? Tokens.Color.buttonFill : Tokens.Color.background)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Tokens.Color.stroke, lineWidth: selection == range ? 0 : Tokens.Stroke.hairline)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(range.accessibilityIdentifier)
                .accessibilityAddTraits(selection == range ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
    }
}
