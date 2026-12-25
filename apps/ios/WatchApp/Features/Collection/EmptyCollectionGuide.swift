import SwiftUI

/// Where the portfolio line will go. Dashed and gray, so it never reads as a real value.
struct EmptyPortfolioChart: View {
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Path { path in
                path.move(to: CGPoint(x: 0, y: size.height * 0.78))
                path.addCurve(
                    to: CGPoint(x: size.width, y: size.height * 0.24),
                    control1: CGPoint(x: size.width * 0.38, y: size.height * 0.86),
                    control2: CGPoint(x: size.width * 0.56, y: size.height * 0.22)
                )
            }
            .stroke(AppTheme.Color.textTertiary.opacity(0.5), style: StrokeStyle(lineWidth: 2.25, lineCap: .round, dash: [1, 8]))
        }
        .frame(height: AppTheme.Layout.portfolioChartHeight)
        .overlay {
            Text("Your value over time shows up here")
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .padding(.horizontal, AppTheme.Space.sm)
                .padding(.vertical, AppTheme.Space.xs)
                .background(AppTheme.Color.canvas, in: Capsule())
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("portfolio-chart-empty")
    }
}

/// The watch list before the first watch: one row to tap, a hint that points at it, and faded rows for what comes next.
struct EmptyCollectionGuide: View {
    var onAdd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBobbing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hint
                .padding(.leading, AppTheme.Space.xl)
                .padding(.bottom, AppTheme.Space.sm)
            addRow
                .tourTarget(.addWatch)
            ghostRow(SampleWatchCatalog.omegaSpeedmaster, opacity: 0.5)
            ghostRow(SampleWatchCatalog.cartierSantos, opacity: 0.25)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.md)
    }

    private var hint: some View {
        Text("Start here")
            .font(AppTheme.Typography.watchRowTitle)
            .foregroundStyle(AppTheme.Color.canvas)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .background(AppTheme.Color.textPrimary, in: Capsule())
            .overlay(alignment: .bottom) {
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .offset(y: 8)
            }
            .offset(y: isBobbing ? 4 : -2)
            .onAppear {
                guard !reduceMotion, !LaunchConfiguration.isUITestMode else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { isBobbing = true }
            }
            .accessibilityHidden(true)
    }

    private var addRow: some View {
        Button {
            Haptics.mediumImpact()
            onAdd()
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(AppTheme.Color.accent)
                    .frame(width: 60, height: 60)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add your first watch")
                        .font(AppTheme.Typography.watchRowTitle)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text("Take a photo or search by name")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("Add")
                    .font(AppTheme.Typography.inter(size: 14, weight: .semibold, relativeTo: .subheadline))
                    .foregroundStyle(AppTheme.Color.buttonLabel)
                    .fixedSize()
                    .padding(.horizontal, AppTheme.Space.md)
                    .frame(minHeight: AppTheme.Layout.logWearPillHeight)
                    .background(AppTheme.Color.buttonFill, in: Capsule())
            }
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .watchInputField(cornerRadius: AppTheme.Radius.md)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Add your first watch")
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
