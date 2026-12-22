import SwiftUI

/// Compact Collection layout switcher: one bare icon that cycles
/// list → two-column cards → three-column cards → list.
struct CollectionViewModeSwitcher: View {
    @Binding var mode: CollectionViewMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            Haptics.lightImpact()
            withAnimation(AppTheme.Motion.snappy) {
                mode = mode.next
            }
        } label: {
            Image(systemName: mode.systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textPrimary)
                .offset(SoftEnamelGlyph.opticalOffset(for: mode.systemImage))
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityLabel(mode.accessibilityLabel)
        .accessibilityHint(mode.cycleAccessibilityHint)
        .accessibilityValue(mode.accessibilityLabel)
        .accessibilityIdentifier(CollectionViewMode.switcherAccessibilityIdentifier)
        .animation(AppTheme.Motion.snappy, value: mode)
    }
}

/// Equal-height Collection card for two-column and three-column grids.
struct CollectionWatchCard: View {
    let watch: Watch
    var valueCents: Int
    var mode: CollectionViewMode

    var body: some View {
        VStack(spacing: AppTheme.Space.xs) {
            WatchArtworkView(
                watch: watch,
                size: artworkSize,
                presentation: .plain
            )
            .frame(maxWidth: .infinity)
            .frame(height: artworkSize)

            Text(title)
                .font(titleFont)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity)

            Text(CurrencyMath.formatUSD(cents: valueCents))
                .font(AppTheme.Typography.mono(size: valueSize, weight: .medium))
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, AppTheme.Space.xs)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight)
        .tactileCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(watch.displayName), \(CurrencyMath.formatUSD(cents: valueCents))")
        .accessibilityIdentifier(accessibilityID)
    }

    private var isThreeColumn: Bool { mode == .threeColumn }

    private var artworkSize: CGFloat {
        isThreeColumn
            ? AppTheme.Layout.collectionThreeColumnArtwork
            : AppTheme.Layout.collectionTwoColumnArtwork
    }

    private var cardHeight: CGFloat {
        isThreeColumn
            ? AppTheme.Layout.collectionThreeColumnCardHeight
            : AppTheme.Layout.collectionTwoColumnCardHeight
    }

    private var title: String {
        if isThreeColumn {
            return WatchNameFormatting.displayModel(brand: watch.brand, model: watch.model)
        }
        return WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model)
    }

    private var titleFont: Font {
        isThreeColumn
            ? AppTheme.Typography.captionEmphasis
            : AppTheme.Typography.watchRowTitle
    }

    private var valueSize: CGFloat {
        isThreeColumn ? 11 : 13
    }

    private var accessibilityID: String {
        "watch-card-\(watch.brand ?? "watch")"
    }
}
