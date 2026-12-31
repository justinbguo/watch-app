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
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.Color.textPrimary)
                .offset(ButtonGlyph.opticalOffset(for: mode.systemImage))
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
        }
        .buttonStyle(QuietButtonStyle())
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
    var valueCents: Int?
    var gainCents: Int?
    var tenthsOfPercent: Int?
    var mode: CollectionViewMode
    var locksPrices: Bool = false
    var unlockPrices: (() -> Void)? = nil
    var publishesAccessibilityID: Bool = true

    private var deltaText: String {
        gainCents.map { PortfolioChartFormatting.deltaLine(cents: $0, tenthsOfPercent: tenthsOfPercent) } ?? ""
    }

    private var priceText: String {
        valueCents.map { CurrencyMath.formatUSD(cents: $0) } ?? WatchValueCopy.none
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            StudioWatchTile(shape: isThreeColumn ? .square : .portrait) {
                WatchArtworkView(
                    watch: watch,
                    size: artworkSize,
                    presentation: .studio
                )
            }

            Text(title)
                .font(isThreeColumn ? AppTheme.Typography.editorialCardTitleCompact : AppTheme.Typography.editorialCardTitle)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(isThreeColumn ? 2 : 1)
                .truncationMode(.tail)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: isThreeColumn ? 32 : nil, alignment: .topLeading)
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                LockedPrice(locked: locksPrices, unlock: { unlockPrices?() }, lockSize: isThreeColumn ? 9 : 10) {
                    Text(priceText)
                        .font(priceText.contains(where: \.isNumber)
                            ? AppTheme.Typography.mono(size: isThreeColumn ? 13 : 14, weight: .medium)
                            : AppTheme.Typography.inter(size: isThreeColumn ? 13 : 14, weight: .regular, relativeTo: .footnote))
                        .monospacedDigit()
                        .tracking(priceText.contains(where: \.isNumber) ? AppTheme.Tracking.numeric : 0)
                        .foregroundStyle(AppTheme.Color.textPrimary.opacity(0.78))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityLabel(locksPrices ? LockedPriceCopy.accessibilityLabel : priceText)
                }
                if !deltaText.isEmpty {
                    LockedPrice(locked: locksPrices, unlock: { unlockPrices?() }, showsLock: false) {
                        Text(deltaText)
                            .font(AppTheme.Typography.mono(size: isThreeColumn ? 11 : 12, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(gainCents.map { $0 >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative } ?? AppTheme.Color.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .accessibilityLabel(locksPrices ? LockedPriceCopy.accessibilityLabel : deltaText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: cardHeight, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(locksPrices ? "\(watch.displayName), \(LockedPriceCopy.accessibilityLabel)" : "\(watch.displayName), \(priceText), \(deltaText)")
        .background(alignment: .topLeading) {
            if publishesAccessibilityID {
                AccessibilityStageMarker(identifier: accessibilityID)
            }
        }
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
        WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model)
    }

    private var accessibilityID: String {
        "watch-card-\(watch.brand ?? "watch")"
    }
}
