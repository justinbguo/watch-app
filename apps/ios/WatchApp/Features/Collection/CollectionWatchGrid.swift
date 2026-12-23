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
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textPrimary)
                .offset(SoftEnamelGlyph.opticalOffset(for: mode.systemImage))
                .frame(
                    width: AppTheme.Layout.collectionViewToggleSize,
                    height: AppTheme.Layout.collectionViewToggleSize
                )
                .overlay {
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .strokeBorder(AppTheme.Color.viewToggleOutline, lineWidth: AppTheme.Stroke.hairline)
                }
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
/// The watch sits in a studio tile; the caption floats on the canvas below.
struct CollectionWatchCard: View {
    let watch: Watch
    var valueCents: Int
    var mode: CollectionViewMode

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            StudioWatchTile(height: tileHeight) {
                WatchArtworkView(
                    watch: watch,
                    size: artworkSize,
                    presentation: .plain
                )
            }

            EditorialFloatingCaption(
                title: title,
                priceText: CurrencyMath.formatUSD(cents: valueCents),
                compact: isThreeColumn
            )
        }
        .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight, alignment: .top)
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

    private var tileHeight: CGFloat {
        isThreeColumn
            ? AppTheme.Layout.collectionThreeColumnTileHeight
            : AppTheme.Layout.collectionTwoColumnTileHeight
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

    private var accessibilityID: String {
        "watch-card-\(watch.brand ?? "watch")"
    }
}
