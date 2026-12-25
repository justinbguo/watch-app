import SwiftUI

/// Compact Soft Enamel Bevel filter pill. Selected state uses emerald enamel and a white label.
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
            SoftEnamelLabel(
                content: .text(title),
                size: .filterPill,
                kind: isSelected ? .emerald : .porcelain,
                foreground: isSelected ? AppTheme.Color.buttonLabel : AppTheme.Color.textSecondary
            )
            .padding(.horizontal, AppTheme.Layout.filterPillHorizontalPadding)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: AppTheme.Layout.filterPillHeight)
            .fixedSize(horizontal: !fillsWidth, vertical: false)
        }
        .buttonStyle(
            SoftEnamelButtonStyle(
                kind: isSelected ? .emerald : .porcelain,
                shape: .capsule,
                expandsHitTarget: true,
                compactGlow: true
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
                        primary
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
                        secondary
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
            .accessibilityIdentifier(accessibilityID)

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
        valueCents: Int,
        gainCents: Int,
        tenthsOfPercent: Int?,
        showsDivider: Bool
    ) {
        self.title = WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model)
        self.reference = watch.reference
        self.artwork = WatchArtworkView(watch: watch, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
        self.leadingRank = nil
        self.showsDivider = showsDivider
        self.accessibilityID = "watch-row-\(watch.brand ?? "watch")"
        self.accessibilityLabel = watch.displayName
        self.primary = WatchListMoney(cents: valueCents)
        self.secondary = WatchListMetric(
            text: PortfolioChartFormatting.deltaLine(cents: gainCents, tenthsOfPercent: tenthsOfPercent),
            cents: gainCents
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

    var body: some View {
        if let cents {
            Text(CurrencyMath.formatUSD(cents: cents))
                .font(AppTheme.Typography.watchRowPrice)
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
        }
    }
}

struct WatchListMetric: View {
    var text: String
    var cents: Int?

    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(AppTheme.Typography.watchRowMetric)
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(metricColor)
                .lineLimit(1)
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
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Horizontal Editorial Rail. Used for Collection timeframes and sort.
struct EditorialRailRow<Option: Identifiable & Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    var title: (Option) -> String
    var accessibilityID: (Option) -> String
    var fillsWidth: Bool = false

    var body: some View {
        Group {
            if fillsWidth {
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
        .buttonStyle(SoftEnamelTextButtonStyle())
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
    var priceText: String
    var deltaText: String? = nil
    var deltaCents: Int? = nil
    var compact: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            Text(title)
                .font(compact ? AppTheme.Typography.editorialCardTitleCompact : AppTheme.Typography.editorialCardTitle)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(priceText)
                .font(AppTheme.Typography.mono(size: compact ? 13 : 14, weight: .medium))
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textPrimary.opacity(0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let deltaText, !deltaText.isEmpty {
                Text(deltaText)
                    .font(AppTheme.Typography.mono(size: compact ? 11 : 12, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(deltaColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var deltaColor: Color {
        guard let deltaCents else { return AppTheme.Color.textSecondary }
        return deltaCents >= 0 ? AppTheme.Color.positive : AppTheme.Color.negative
    }
}

/// Horizontal brand tabs with a `#006039` active underline.
struct BrandSegmentTabs: View {
    let brands: [String]
    @Binding var selection: String
    var accessibilityPrefix: String = "brand-tab"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppTheme.Space.md) {
                    ForEach(brands, id: \.self) { brand in
                        Button {
                            Haptics.selection()
                            selection = brand
                        } label: {
                            VStack(spacing: 6) {
                                Text(brand)
                                    .font(selection == brand ? AppTheme.Typography.headline : AppTheme.Typography.callout)
                                    .tracking(AppTheme.Tracking.tight)
                                    .foregroundStyle(selection == brand ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
                                    .lineLimit(1)
                                Capsule()
                                    .fill(selection == brand ? AppTheme.Color.buttonFill : Color.clear)
                                    .frame(height: AppTheme.Layout.brandTabUnderline)
                            }
                            .frame(minHeight: AppTheme.TapTarget.minimum)
                        }
                        .buttonStyle(SoftEnamelTextButtonStyle())
                        .accessibilityIdentifier(tabID(brand))
                        .accessibilityAddTraits(selection == brand ? [.isSelected] : [])
                        .id(brand)
                    }
                }
                .padding(.horizontal, AppTheme.Space.md)
                .animation(AppTheme.Motion.snappy, value: selection)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: selection) { _, newValue in
                withAnimation(AppTheme.Motion.snappy) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "brand-segment-tabs")
        }
    }

    private func tabID(_ brand: String) -> String {
        let slug = brand
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        return "\(accessibilityPrefix)-\(slug)"
    }
}

/// Thumb-zone dock: leading icon, center search, trailing dismiss.
struct BottomSearchDock: View {
    @Binding var query: String
    var placeholder: String
    var leadingSystemImage: String
    var leadingAccessibilityLabel: String
    var leadingAccessibilityID: String
    var searchAccessibilityID: String
    var dismissAccessibilityID: String
    var onLeading: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.Space.sm) {
            dockCircleButton(
                systemImage: leadingSystemImage,
                accessibilityLabel: leadingAccessibilityLabel,
                accessibilityID: leadingAccessibilityID,
                action: onLeading
            )

            HStack(spacing: AppTheme.Space.xs) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.Color.textTertiary)
                TextField(placeholder, text: $query)
                    .font(AppTheme.Typography.callout)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .accessibilityIdentifier(searchAccessibilityID)
            }
            .padding(.horizontal, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.bottomDockButton)
            .watchSearchField()

            dockCircleButton(
                systemImage: "xmark",
                accessibilityLabel: "Close",
                accessibilityID: dismissAccessibilityID,
                action: onDismiss
            )
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.sm)
        .padding(.bottom, AppTheme.Space.sm)
        .background(AppTheme.Color.canvas.opacity(0.96))
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "bottom-search-dock")
        }
    }

    private func dockCircleButton(
        systemImage: String,
        accessibilityLabel: String,
        accessibilityID: String,
        action: @escaping () -> Void
    ) -> some View {
        CircularIconButton(
            systemImage: systemImage,
            diameter: AppTheme.Layout.bottomDockButton,
            accessibilityID: accessibilityID,
            accessibilityLabel: accessibilityLabel,
            action: action
        )
    }
}

/// Two-column catalog line card with a tonal wash, watch visual, and ref-count pill.
struct CatalogLineCard: View {
    let line: WatchCatalogLine
    var artworkSize: CGFloat = AppTheme.Layout.catalogLineArtwork
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                artwork
                    .frame(maxWidth: .infinity)
                    .frame(height: artworkSize)

                Text(line.name)
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)

                Text(line.referenceCountLabel)
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .padding(.horizontal, AppTheme.Space.xs)
                    .padding(.vertical, 3)
                    .background(AppTheme.Color.surface.opacity(0.72))
                    .clipShape(Capsule())
            }
            .padding(AppTheme.Space.xs)
            .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.catalogLineCardHeight, alignment: .topLeading)
            .background(cardWash)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier(line.accessibilityIdentifier)
        .accessibilityLabel("\(line.brand) \(line.name), \(line.referenceCountLabel)")
    }

    @ViewBuilder
    private var artwork: some View {
        if let sample = line.artworkReference ?? line.references.first {
            WatchArtworkView(sample: sample, size: artworkSize, presentation: .plain)
        } else {
            Image(systemName: "watch.analog")
                .font(.system(size: 36, weight: .regular))
                .foregroundStyle(AppTheme.Color.textTertiary)
        }
    }

    private var cardWash: LinearGradient {
        LinearGradient(
            colors: [
                AppTheme.Color.surfaceSecondary,
                AppTheme.Color.accentMuted.opacity(0.85)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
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
            .accessibilityLabel("Sample data")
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

                RotatingEmoji()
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
        if let photoData, let uiImage = UIImage(data: photoData) {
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
struct RotatingEmoji: View {
    static let emojis = ["🔥", "👀", "😍", "⌚️", "💎", "🙌"]
    static let interval: TimeInterval = 2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0

    var body: some View {
        ZStack {
            Text(Self.emojis[index])
                .font(.system(size: 26))
                .id(index)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
        }
        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
        .accessibilityHidden(true)
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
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

/// Compact `#006039` unread mark for inbox rows and the Feed messages icon.
struct UnreadBadgeDot: View {
    var body: some View {
        Circle()
            .fill(AppTheme.Color.buttonFill)
            .frame(width: AppTheme.Layout.unreadBadge, height: AppTheme.Layout.unreadBadge)
            .accessibilityHidden(true)
    }
}

/// Circular collector initial used on Feed, inbox, and thread headers.
struct CollectorAvatar: View {
    let name: String
    var size: CGFloat = AppTheme.Layout.messageAvatar

    var body: some View {
        Text(String(name.prefix(1)))
            .font(size >= 40 ? AppTheme.Typography.headline : AppTheme.Typography.captionEmphasis)
            .foregroundStyle(AppTheme.Color.textPrimary)
            .frame(width: size, height: size)
            .background(AppTheme.Color.accentMuted)
            .clipShape(Circle())
            .accessibilityHidden(true)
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
                style: context.artworkStyle,
                reference: context.reference,
                brand: context.brand,
                model: context.model,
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
                if !context.reference.isEmpty {
                    Text(context.reference)
                        .font(AppTheme.Typography.watchRowReference)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: AppTheme.Space.xs)

            if context.marketValueCents > 0 {
                Text(CurrencyMath.formatUSD(cents: context.marketValueCents))
                    .font(AppTheme.Typography.watchRowPrice)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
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

