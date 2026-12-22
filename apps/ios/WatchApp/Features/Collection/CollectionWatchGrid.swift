import SwiftUI

/// Compact Collection layout switcher: list, two-column cards, three-column cards.
struct CollectionViewModeSwitcher: View {
    @Binding var mode: CollectionViewMode

    var body: some View {
        HStack(spacing: AppTheme.Space.xxs) {
            ForEach(CollectionViewMode.allCases) { option in
                modeButton(option)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("collection-view-switcher")
        .animation(AppTheme.Motion.snappy, value: mode)
    }

    private func modeButton(_ option: CollectionViewMode) -> some View {
        let selected = mode == option
        return Button {
            guard mode != option else { return }
            Haptics.selection()
            withAnimation(AppTheme.Motion.snappy) {
                mode = option
            }
        } label: {
            SoftEnamelLabel(
                content: .icon(option.systemImage),
                size: .filterPill,
                kind: selected ? .emerald : .porcelain,
                foreground: selected ? AppTheme.Color.buttonLabel : AppTheme.Color.textSecondary
            )
            .frame(width: AppTheme.Layout.headerPillHeight, height: AppTheme.Layout.headerPillHeight)
        }
        .buttonStyle(
            SoftEnamelButtonStyle(
                kind: selected ? .emerald : .porcelain,
                shape: .capsule,
                expandsHitTarget: true
            )
        )
        .accessibilityLabel(option.accessibilityLabel)
        .accessibilityIdentifier(option.accessibilityIdentifier)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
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
