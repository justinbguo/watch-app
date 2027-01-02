import SwiftUI

/// A watch's maker and model share one hierarchy across scan, detail, and purchase context.
struct GalleryWatchIdentity: View {
    var brand: String?
    var model: String?
    var centered = false
    var font: Font = AppTheme.Typography.galleryModel
    var accessibilityID: String? = nil

    var body: some View {
        Text(WatchNameFormatting.displayTitle(brand: brand, model: model))
            .font(font)
            .tracking(AppTheme.Tracking.title)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .multilineTextAlignment(centered ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(accessibilityID ?? "")
    }
}

/// A short, aligned evidence row instead of a comma-separated description.
struct GalleryFactRow: View {
    struct Fact: Identifiable {
        let title: String
        let value: String
        var id: String { title }
    }
    let facts: [Fact]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: AppTheme.Space.sm) {
            HairlineDivider()
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.md))
                : AnyLayout(HStackLayout(alignment: .top, spacing: AppTheme.Space.md))
            layout {
                ForEach(facts) { fact in
                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                        Text(fact.value)
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(fact.title)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            HairlineDivider()
        }
    }
}

/// Brand and model form one title with equal size, weight and color.
struct GalleryWatchCaption: View {
    var brand: String?
    var model: String?
    var compact = false

    var body: some View {
        Text(WatchNameFormatting.displayTitle(brand: brand, model: model))
            .font(compact ? AppTheme.Typography.editorialCardTitleCompact : AppTheme.Typography.editorialCardTitle)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .lineLimit(2)
            .frame(maxWidth: .infinity, minHeight: compact ? 32 : 38, alignment: .topLeading)
    }
}

/// Compact filter pill. Selected state uses a flat emerald fill and a white label.
struct CompactFilterPill: View {
    let title: String
    var isSelected: Bool
    var accessibilityID: String
    var fillsWidth: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            FlatButtonLabel(
                content: .text(title),
                size: .filterPill,
                kind: isSelected ? .emerald : .quiet,
                foreground: isSelected ? AppTheme.Color.buttonLabel : AppTheme.Color.textSecondary
            )
            .padding(.horizontal, AppTheme.Layout.filterPillHorizontalPadding)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: AppTheme.Layout.filterPillHeight)
            .fixedSize(horizontal: !fillsWidth, vertical: false)
        }
        .buttonStyle(
            FlatButtonStyle(
                kind: isSelected ? .emerald : .quiet,
                shape: .capsule,
                expandsHitTarget: true
            )
        )
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Horizontal row of `CompactFilterPill` values. Used for chart ranges and Collection sort.
struct PillSelectorRow<Option: Identifiable & Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    var title: (Option) -> String
    var accessibilityID: (Option) -> String
    var fillsWidth: Bool = false

    var body: some View {
        Group {
            if fillsWidth {
                HStack(spacing: AppTheme.Space.xs) {
                    ForEach(options) { option in
                        CompactFilterPill(
                            title: title(option),
                            isSelected: selection == option,
                            accessibilityID: accessibilityID(option),
                            fillsWidth: true
                        ) {
                            selection = option
                        }
                    }
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    pillRow
                    ScrollView(.horizontal, showsIndicators: false) {
                        pillRow
                            .padding(.vertical, AppTheme.Space.xs)
                    }
                    .scrollIndicators(.hidden)
                    .scrollClipDisabled()
                    .padding(.vertical, -AppTheme.Space.xs)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
        .animation(AppTheme.Motion.snappy, value: selection)
        .accessibilityElement(children: .contain)
    }

    private var pillRow: some View {
        HStack(spacing: AppTheme.Space.xs) {
            ForEach(options) { option in
                CompactFilterPill(
                    title: title(option),
                    isSelected: selection == option,
                    accessibilityID: accessibilityID(option)
                ) {
                    selection = option
                }
            }
        }
    }
}

/// Shared Collection and Wishlist watch row.
/// Line 1: Brand + Model and a non-truncating primary value.
/// Line 2: fixed 12 pt mono reference and a non-truncating secondary metric.
struct WatchListRow<Primary: View, Secondary: View>: View {
    let title: String
    var reference: String?
    var artwork: WatchArtworkView
    var leadingRank: Int? = nil
    var showsDivider: Bool = true
    var accessibilityID: String
    var accessibilityLabel: String
    var locksPrices: Bool = false
    var unlockPrices: (() -> Void)? = nil
    var publishesAccessibilityID: Bool = true
    @ViewBuilder var primary: Primary
    @ViewBuilder var secondary: Secondary

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                if let leadingRank {
                    Text("\(leadingRank)")
                        .font(AppTheme.Typography.mono(size: 15, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textTertiary)
                        .frame(width: 18, alignment: .leading)
                }

                artwork
                    .frame(width: AppTheme.Layout.watchRowArtwork, height: AppTheme.Layout.watchRowArtwork)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                        Text(title)
                            .font(AppTheme.Typography.watchRowTitle)
                            .tracking(AppTheme.Tracking.headline)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        LockedPrice(locked: locksPrices, unlock: { unlockPrices?() }, lockSize: 10) {
                            primary
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                        if let reference, !reference.isEmpty {
                            Text(reference)
                                .font(AppTheme.Typography.watchRowReference)
                                .monospacedDigit()
                                .tracking(AppTheme.Tracking.numeric)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Spacer(minLength: 0)
                        }
                        LockedPrice(locked: locksPrices, unlock: { unlockPrices?() }, showsLock: false) {
                            secondary
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Layout.watchRowVerticalPadding)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityLabel)
            .background(alignment: .topLeading) {
                if publishesAccessibilityID {
                    AccessibilityStageMarker(identifier: accessibilityID)
                }
            }

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, dividerInset)
            }
        }
    }

    private var dividerInset: CGFloat {
        var inset = AppTheme.Space.md + AppTheme.Layout.watchRowArtwork + AppTheme.Space.sm
        if leadingRank != nil {
            inset += 18 + AppTheme.Space.sm
        }
        return inset
    }
}

extension WatchListRow where Primary == WatchListMoney, Secondary == WatchListMetric {
    init(
        watch: Watch,
        valueCents: Int?,
        gainCents: Int?,
        tenthsOfPercent: Int?,
        showsDivider: Bool,
        locksPrices: Bool = false,
        unlockPrices: (() -> Void)? = nil,
        publishesAccessibilityID: Bool = true
    ) {
        self.title = WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model)
        self.reference = watch.reference
        self.artwork = WatchArtworkView(watch: watch, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
        self.leadingRank = nil
        self.showsDivider = showsDivider
        self.accessibilityID = "watch-row-\(watch.brand ?? "watch")"
        self.accessibilityLabel = watch.displayName
        self.locksPrices = locksPrices
        self.unlockPrices = unlockPrices
        self.publishesAccessibilityID = publishesAccessibilityID
        self.primary = WatchListMoney(
            cents: valueCents,
            missing: WatchValueCopy.none,
            accessibilityName: locksPrices ? LockedPriceCopy.accessibilityLabel : nil
        )
        self.secondary = WatchListMetric(
            text: gainCents.map { PortfolioChartFormatting.deltaLine(cents: $0, tenthsOfPercent: tenthsOfPercent) } ?? "",
            cents: gainCents,
            accessibilityName: locksPrices ? LockedPriceCopy.accessibilityLabel : nil
        )
    }
}

extension WatchListRow where Primary == WatchListMoney, Secondary == WatchListMetric {
    init(wishlistItem item: WishlistItem, rank: Int, showsDivider: Bool) {
        self.title = WatchNameFormatting.displayTitle(brand: item.brand, model: item.model)
        self.reference = item.reference
        self.artwork = WatchArtworkView(item: item, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
        self.leadingRank = rank
        self.showsDivider = showsDivider
        self.accessibilityID = "wishlist-row-\(item.brand ?? "watch")"
        self.accessibilityLabel = item.displayName
        self.locksPrices = false
        self.unlockPrices = nil
        self.publishesAccessibilityID = true
        if let price = item.estimatedPriceCents {
            self.primary = WatchListMoney(cents: price)
        } else {
            self.primary = WatchListMoney(cents: nil)
        }
        self.secondary = WatchListMetric(text: "", cents: nil)
    }
}

struct WatchListMoney: View {
    var cents: Int?
    var missing: String? = nil
    var accessibilityName: String? = nil

    var body: some View {
        if let cents {
            Text(CurrencyMath.formatUSD(cents: cents))
                .font(AppTheme.Typography.watchRowPrice)
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .accessibilityLabel(accessibilityName ?? CurrencyMath.formatUSD(cents: cents))
        } else if let missing {
            Text(missing)
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .lineLimit(1)
        }
    }
}

struct WatchListMetric: View {
    var text: String
    var cents: Int?
    var accessibilityName: String? = nil

    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(AppTheme.Typography.watchRowMetric)
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(metricColor)
                .lineLimit(1)
                .accessibilityLabel(accessibilityName ?? text)
        }
    }

    private var metricColor: Color {
        guard let cents else { return AppTheme.Color.textSecondary }
        return cents >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative
    }
}

/// Bare Collection timeframe and sort tabs. Active state is a 2 pt ink underline.
struct EditorialRailTab: View {
    let title: String
    var isSelected: Bool
    var accessibilityID: String
    var fillsWidth: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(spacing: 6) {
                Text(title)
                    .font(isSelected ? AppTheme.Typography.editorialRailSelected : AppTheme.Typography.editorialRail)
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(isSelected ? AppTheme.Color.textPrimary : AppTheme.Color.textTertiary)
                    .lineLimit(1)
                    .frame(maxWidth: fillsWidth ? .infinity : nil)
                Rectangle()
                    .fill(isSelected ? AppTheme.Color.textPrimary : Color.clear)
                    .frame(height: AppTheme.Layout.editorialRailUnderline)
            }
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Horizontal Editorial Rail. Used for Collection timeframes and sort.
struct EditorialRailRow<Option: Identifiable & Hashable>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let options: [Option]
    @Binding var selection: Option
    var title: (Option) -> String
    var accessibilityID: (Option) -> String
    var fillsWidth: Bool = false

    var body: some View {
        Group {
            if fillsWidth && !typeSize.isAccessibilitySize {
                HStack(spacing: AppTheme.Space.sm) {
                    ForEach(options) { option in
                        EditorialRailTab(
                            title: title(option),
                            isSelected: selection == option,
                            accessibilityID: accessibilityID(option),
                            fillsWidth: true
                        ) {
                            selection = option
                        }
                    }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppTheme.Space.md) {
                        ForEach(options) { option in
                            EditorialRailTab(
                                title: title(option),
                                isSelected: selection == option,
                                accessibilityID: accessibilityID(option)
                            ) {
                                selection = option
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .animation(AppTheme.Motion.snappy, value: selection)
        .accessibilityElement(children: .contain)
    }
}

/// Wishlist Matte Chalk category and brand tabs. Zero resting borders.
struct MatteChalkTab: View {
    let title: String
    var isSelected: Bool
    var accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(AppTheme.Typography.filterPill)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(isSelected ? AppTheme.Color.matteChalkActiveInk : AppTheme.Color.matteChalkInactiveInk)
                .lineLimit(1)
                .padding(.horizontal, AppTheme.Space.sm)
                .frame(minHeight: AppTheme.Layout.filterPillHeight)
        }
        .buttonStyle(QuietButtonStyle())
        .background(isSelected ? AppTheme.Color.matteChalkActiveFill : AppTheme.Color.matteChalkInactiveFill)
        .clipShape(Capsule())
        .frame(minHeight: AppTheme.TapTarget.minimum)
        .contentShape(Rectangle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

enum StudioWatchTileShape: Equatable {
    /// 2-column cards: portrait-square hero, about 1:1.08.
    case portrait
    /// 3-column cards: square stage.
    case square

    var aspectRatio: CGFloat {
        switch self {
        case .portrait: return AppTheme.Layout.studioTilePortraitAspect
        case .square: return AppTheme.Layout.studioTileSquareAspect
        }
    }
}

/// Softly spotlit matte studio tile. Watch cutouts stay transparent and borderless.
struct StudioWatchTile<Artwork: View>: View {
    var shape: StudioWatchTileShape = .portrait
    @ViewBuilder var artwork: Artwork

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.Color.studioTile)
            RadialGradient(
                colors: [
                    AppTheme.Color.studioTileHighlight.opacity(0.98),
                    AppTheme.Color.studioTile.opacity(0.35),
                    Color.clear
                ],
                center: .center,
                startRadius: 6,
                endRadius: 160
            )
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            artwork
                .padding(.horizontal, AppTheme.Layout.studioTileHorizontalPadding)
                .padding(.vertical, AppTheme.Layout.studioTileVerticalPadding)
        }
        .aspectRatio(shape.aspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }
}

/// Editorial floating caption under a studio tile: quiet title, mono price, and optional gain/loss delta.
struct EditorialFloatingCaption: View {
    let title: String
    var brand: String? = nil
    var priceText: String
    var deltaText: String? = nil
    var deltaCents: Int? = nil
    var compact: Bool = false
    var locksPrices: Bool = false
    var unlockPrices: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            if let brand {
                GalleryWatchCaption(brand: brand, model: title, compact: compact)
            } else {
                Text(title)
                    .font(compact ? AppTheme.Typography.editorialCardTitleCompact : AppTheme.Typography.editorialCardTitle)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: compact ? 32 : 38, alignment: .topLeading)
            }
            LockedPrice(locked: locksPrices, unlock: { unlockPrices?() }, lockSize: compact ? 9 : 10) {
                Text(priceText)
                    .font(hasPrice
                        ? AppTheme.Typography.mono(size: compact ? 13 : 14, weight: .medium)
                        : AppTheme.Typography.inter(size: compact ? 13 : 14, weight: .regular, relativeTo: .footnote))
                    .monospacedDigit()
                    .tracking(hasPrice ? AppTheme.Tracking.numeric : 0)
                    .foregroundStyle(AppTheme.Color.textPrimary.opacity(0.78))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let deltaText, !deltaText.isEmpty {
                LockedPrice(locked: locksPrices, unlock: { unlockPrices?() }, showsLock: false) {
                    Text(deltaText)
                        .font(AppTheme.Typography.mono(size: compact ? 11 : 12, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(deltaColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// "No estimate yet" is words, so it uses Inter.
    private var hasPrice: Bool { priceText.contains(where: \.isNumber) }

    private var deltaColor: Color {
        guard let deltaCents else { return AppTheme.Color.textSecondary }
        return deltaCents >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative
    }
}

struct DemoPill: View {
    var body: some View {
        Text("Demo")
            .font(AppTheme.Typography.caption)
            .foregroundStyle(AppTheme.Color.demoPillInk)
            .padding(.horizontal, AppTheme.Space.xs)
            .padding(.vertical, 3)
            .background(AppTheme.Color.demoPillFill)
            .clipShape(Capsule())
            .accessibilityLabel("Demo collection")
            .accessibilityIdentifier("collection-demo-pill")
    }
}

/// Square check mark shared by multi-select options and opt-in rows.
struct CheckboxMark: View {
    var isChecked: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(isChecked ? AppTheme.Color.accent : AppTheme.Color.textSecondary, lineWidth: 2)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(AppTheme.Color.accent)
                .opacity(isChecked ? 1 : 0)
            Image(systemName: "checkmark")
                .font(AppTheme.Typography.captionEmphasis)
                .foregroundStyle(AppTheme.Color.buttonLabel)
                .opacity(isChecked ? 1 : 0)
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

/// Two-column studio card that picks one watch. Used by Log Wear and Compose.
struct SelectableWatchCard<Artwork: View>: View {
    let title: String
    let subtitle: String
    var highlightsSubtitle = false
    let isSelected: Bool
    let accessibilityLabel: String
    let accessibilityID: String
    let action: () -> Void
    @ViewBuilder let artwork: () -> Artwork

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                StudioWatchTile(shape: .portrait) { artwork() }
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(AppTheme.Color.buttonLabel, AppTheme.Color.accent)
                            .padding(AppTheme.Space.xs)
                            .opacity(isSelected ? 1 : 0)
                            .scaleEffect(isSelected ? 1 : 0.95)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppTheme.Typography.editorialCardTitle)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text(subtitle)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(highlightsSubtitle ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
                }
                .lineLimit(1)
                .truncationMode(.tail)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileButtonStyle())
        .animation(AppTheme.Motion.snappy, value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(accessibilityID)
    }
}

/// Collection daily prompt: the last worn watch, a question, and `Log Wear`.
/// The whole card is one button, so the pill is only its label.
struct LogWearCard: View {
    let watch: Watch
    var caption: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.mediumImpact()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                WatchArtworkView(watch: watch, size: AppTheme.Layout.logWearCardArtwork, presentation: .plain)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("What are you wearing?")
                        .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .subheadline))
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .minimumScaleFactor(0.85)
                    Text(caption)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

                Text("Log Wear")
                    .font(AppTheme.Typography.inter(size: 14, weight: .semibold, relativeTo: .subheadline))
                    .foregroundStyle(AppTheme.Color.buttonLabel)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, AppTheme.Space.md)
                    .frame(height: AppTheme.Layout.logWearPillHeight)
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
        .accessibilityLabel("Log a wear")
        .accessibilityValue(caption)
        .accessibilityIdentifier("collection-log-wear")
    }
}

/// Preview card shown on Collection after logging today's wear.
/// Replaces the "What are you wearing?" prompt with the logged watch, photo, and note.
struct LogWearTodayCard: View {
    let watch: Watch
    let entry: WearLogEntry
    var photoData: Data?
    var accessibilityCaption: String
    /// True while a pop-up hides the card.
    var isCovered = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.mediumImpact()
            action()
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                previewThumb

                VStack(alignment: .leading, spacing: 3) {
                    Text("What you got on today")
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.accent)
                    Text(watch.displayName)
                        .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .subheadline))
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                    if let note = entry.note, !note.isEmpty {
                        Text(note)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                RotatingEmoji(isCovered: isCovered)
            }
            .padding(AppTheme.Space.sm)
            .watchInputField(cornerRadius: AppTheme.Radius.md)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("What you got on today: \(watch.displayName)")
        .accessibilityValue(accessibilityCaption)
        .accessibilityIdentifier("collection-log-wear")
    }

    @ViewBuilder
    private var previewThumb: some View {
        if let photoData, let uiImage = PhotoCache.image(from: photoData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                .accessibilityHidden(true)
        } else {
            WatchArtworkView(watch: watch, size: 56, presentation: .studio)
                .frame(width: 64, height: 64)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(AppTheme.Color.surfaceSecondary.opacity(0.6))
                )
                .accessibilityHidden(true)
        }
    }
}

/// Decorative emoji that swaps every two seconds. Reduce Motion holds the first.
/// Tabs stay mounted, so a hidden emoji would keep swapping and redrawing all day.
struct RotatingEmoji: View {
    static let emojis = ["🔥", "👀", "😍", "⌚️", "💎", "🙌"]
    static let interval: TimeInterval = 2

    var isCovered = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isTabActive) private var isTabActive
    @State private var index = 0

    static func rotates(reduceMotion: Bool, isTabActive: Bool, isCovered: Bool) -> Bool {
        !reduceMotion && isTabActive && !isCovered
    }

    private var rotates: Bool {
        Self.rotates(reduceMotion: reduceMotion, isTabActive: isTabActive, isCovered: isCovered)
    }

    var body: some View {
        ZStack {
            Text(Self.emojis[index])
                .font(.system(size: 26))
                .id(index)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
        }
        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
        .accessibilityHidden(true)
        .task(id: rotates) {
            guard rotates else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.interval))
                guard !Task.isCancelled else { return }
                withAnimation(AppTheme.Motion.snappy) {
                    index = (index + 1) % Self.emojis.count
                }
            }
        }
    }
}

/// Unread mark for inbox rows, notifications, and the Feed header icons.
/// Uses `accent`, not `buttonFill`: `#006039` disappears on the Dark background.
struct UnreadBadgeDot: View {
    var body: some View {
        Circle()
            .fill(AppTheme.Color.accent)
            .frame(width: AppTheme.Layout.unreadBadge, height: AppTheme.Layout.unreadBadge)
            .accessibilityHidden(true)
    }
}

/// Circular collector initial used on Feed, inbox, and thread headers.
/// A collector's initial, or your own photo when the collector is you.
struct CollectorAvatar: View {
    @EnvironmentObject private var appState: AppState
    let name: String
    var collectorID: UUID?
    var size: CGFloat = AppTheme.Layout.messageAvatar

    var body: some View {
        CollectorAvatarImage(name: name, image: appState.avatarImage(for: collectorID), size: size)
    }
}

struct CollectorAvatarImage: View {
    let name: String
    let image: UIImage?
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(String(name.prefix(1)))
                    .font(font)
                    .foregroundStyle(AppTheme.Color.textPrimary)
            }
        }
        .frame(width: size, height: size)
        .background(AppTheme.Color.accentMuted)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var font: Font {
        if size >= AppTheme.Layout.collectorProfileAvatar { return AppTheme.Typography.title }
        return size >= 40 ? AppTheme.Typography.headline : AppTheme.Typography.captionEmphasis
    }
}

/// Compact watch pill: Brand Model plus a 12 pt mono reference.
struct WatchContextPill: View {
    let context: MessageWatchContext

    var body: some View {
        HStack(spacing: 4) {
            Text(context.pillTitle)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .lineLimit(1)
            if !context.reference.isEmpty {
                Text("·")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textTertiary)
                Text(context.reference)
                    .font(AppTheme.Typography.watchRowReference)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Watch attached to a 1:1 thread: cutout, Brand Model, mono ref, market value.
struct WatchContextCard: View {
    let context: MessageWatchContext

    var body: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            WatchArtworkView(
                brand: context.brand,
                reference: context.reference,
                watchName: context.displayTitle,
                size: AppTheme.Layout.watchContextArtwork,
                presentation: .plain
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(context.displayTitle)
                    .font(AppTheme.Typography.watchRowTitle)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !context.reference.isEmpty {
                    Text(context.reference)
                        .font(AppTheme.Typography.watchRowReference)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)

            if context.marketValueCents > 0 {
                Text(CurrencyMath.formatUSD(cents: context.marketValueCents))
                    .font(AppTheme.Typography.watchRowPrice)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Layout.watchRowVerticalPadding)
        .background(AppTheme.Color.surface)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("message-watch-context")
        .accessibilityLabel(watchContextAccessibilityLabel)
    }

    private var watchContextAccessibilityLabel: String {
        var parts = [context.displayTitle]
        if !context.reference.isEmpty {
            parts.append(context.reference)
        }
        if context.marketValueCents > 0 {
            parts.append(CurrencyMath.formatUSD(cents: context.marketValueCents))
        }
        return parts.joined(separator: ", ")
    }
}

/// Bottom composer: rounded field and `#006039` send. Send stays disabled while empty.
struct MessageComposerBar: View {
    @Binding var text: String
    var placeholder: String = "Message"
    var inputAccessibilityID: String = "message-composer-input"
    var sendAccessibilityID: String = "message-composer-send"
    var focus: FocusState<Bool>.Binding? = nil
    var onSend: () -> Void

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: AppTheme.Space.sm) {
            TextField(placeholder, text: $text, axis: .vertical)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1...4)
                .padding(.horizontal, AppTheme.Space.sm)
                .padding(.vertical, 10)
                .frame(minHeight: AppTheme.Layout.messageComposerMinHeight)
                .watchInputField(cornerRadius: AppTheme.Radius.lg)
                .modifier(OptionalFocus(binding: focus))
                .accessibilityIdentifier(inputAccessibilityID)

            CircularIconButton(
                systemImage: "arrow.up",
                kind: .emerald,
                diameter: AppTheme.Layout.messageComposerMinHeight,
                accessibilityID: sendAccessibilityID,
                accessibilityLabel: "Send",
                isEnabled: canSend,
                filled: true,
                action: onSend
            )
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.xs)
        .padding(.bottom, AppTheme.Space.xs)
        .background(AppTheme.Color.canvas)
        .accessibilityElement(children: .contain)
    }
}

enum LockedPriceCopy {
    static let accessibilityLabel = "Locked, unlock with Pro"
}

/// Blurs a locked market value and marks it with a quiet lock. Never a pill.
struct LockedPrice<Content: View>: View {
    var locked: Bool
    var unlock: () -> Void
    /// Header totals and row prices show the lock. Gain and secondary metrics do not.
    var showsLock: Bool = true
    /// Charts keep their line and area readable.
    var blursContent: Bool = true
    /// Price labels hug their text. Charts and other flexible content must keep the proposed width.
    var hugsContent: Bool = true
    var lockSize: CGFloat = 11
    var accessibilityID: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        if locked {
            Button(action: unlock) {
                HStack(alignment: .center, spacing: AppTheme.Space.xxs) {
                    content
                        .blur(radius: blursContent ? 6 : 0)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    if showsLock {
                        Image(systemName: "lock.fill")
                            .font(.system(size: lockSize, weight: .medium))
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(QuietButtonStyle())
            .fixedSize(horizontal: hugsContent, vertical: false)
            .frame(maxWidth: hugsContent ? nil : .infinity, alignment: .leading)
            .accessibilityLabel(LockedPriceCopy.accessibilityLabel)
            .modifier(OptionalAccessibilityIdentifier(accessibilityID))
        } else {
            content
        }
    }
}

private struct OptionalAccessibilityIdentifier: ViewModifier {
    var identifier: String?

    init(_ identifier: String?) {
        self.identifier = identifier
    }

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

private struct OptionalFocus: ViewModifier {
    var binding: FocusState<Bool>.Binding?

    func body(content: Content) -> some View {
        if let binding {
            content.focused(binding)
        } else {
            content
        }
    }
}
