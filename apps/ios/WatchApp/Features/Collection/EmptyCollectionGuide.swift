import SwiftUI

/// A flat gray line while the collection is worth $0.
struct EmptyPortfolioChart: View {
    var body: some View {
        Capsule()
            .fill(AppTheme.Color.textTertiary.opacity(0.5))
            .frame(height: 2.25)
            .frame(height: AppTheme.Layout.portfolioChartHeight)
            .accessibilityElement()
            .accessibilityLabel("No value yet")
            .accessibilityIdentifier("portfolio-chart-empty")
    }
}

/// The watch list before the first watch: a hint that points up at the plus button, and faded rows for what comes next.
struct EmptyCollectionGuide: View {
    var onAdd: () -> Void

    /// From the right edge of the header row to the middle of its plus. The view switcher and share icons sit after it.
    private static let plusInset = AppTheme.TapTarget.minimum * 2.5 - AppTheme.Space.sm

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBobbing = false

    var body: some View {
        VStack(spacing: AppTheme.Space.sm) {
            hint
                .frame(width: Self.plusInset * 2)
                .frame(maxWidth: .infinity, alignment: .trailing)
            VStack(spacing: 0) {
                ghostRow(SampleWatchCatalog.omegaSpeedmaster, opacity: 0.6)
                ghostRow(SampleWatchCatalog.cartierSantos, opacity: 0.35)
                ghostRow(SampleWatchCatalog.rolexSubmariner, opacity: 0.2)
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.xs)
    }

    private var hint: some View {
        Button {
            Haptics.mediumImpact()
            onAdd()
        } label: {
            VStack(spacing: 1) {
                Text("Start here")
                    .font(AppTheme.Typography.watchRowTitle)
                Text("Add your first watch")
                    .font(AppTheme.Typography.caption)
                    .opacity(0.8)
            }
            .fixedSize()
            .foregroundStyle(AppTheme.Color.canvas)
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.xs)
            .background(AppTheme.Color.textPrimary, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(alignment: .top) {
                Image(systemName: "arrowtriangle.up.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .offset(y: -8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileButtonStyle())
        .offset(y: isBobbing ? -2 : 4)
        .onAppear {
            guard !reduceMotion, !LaunchConfiguration.isUITestMode else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { isBobbing = true }
        }
        .accessibilityLabel("Start here. Add your first watch")
        .accessibilityIdentifier("collection-empty-add")
    }

    private func ghostRow(_ watch: SampleWatchReference, opacity: Double) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            CatalogWatchArtwork(sample: watch, size: AppTheme.Layout.watchRowArtwork)
                .saturation(0)
                .opacity(0.35)
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Capsule().frame(width: 132, height: 10)
                Capsule().frame(width: 72, height: 8)
            }
            Spacer(minLength: 0)
            Capsule().frame(width: 56, height: 10)
        }
        .foregroundStyle(AppTheme.Color.stroke)
        .padding(.vertical, AppTheme.Layout.watchRowVerticalPadding)
        .opacity(opacity)
        .accessibilityHidden(true)
    }
}
