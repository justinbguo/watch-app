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

/// The watch list before the first watch: a hint that points up at the plus button.
struct EmptyCollectionGuide: View {
    var onAdd: () -> Void

    /// From the right edge of the header row to the middle of its plus. The view switcher and share icons sit after it.
    private static let plusInset = AppTheme.TapTarget.minimum * 2.5 - AppTheme.Space.sm

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBobbing = false

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                PrimaryButton(title: "Add your first watch", accessibilityID: "collection-empty-add", action: onAdd)
                    .padding(.horizontal, AppTheme.Space.screenHorizontal)
            } else {
                hint
                    .frame(width: Self.plusInset * 2)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, AppTheme.Space.screenHorizontal)
            }
        }
        .padding(.top, AppTheme.Space.xs)
    }

    private var hint: some View {
        Button {
            Haptics.mediumImpact()
            onAdd()
        } label: {
            Text("Add your first watch")
                .font(AppTheme.Typography.watchRowTitle)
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
        .accessibilityLabel("Add your first watch")
        .accessibilityIdentifier("collection-empty-add")
    }
}
