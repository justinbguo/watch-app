import SwiftUI
import UIKit

/// Content-hugging TimeBox Story Poster. Editor chrome stays off this view so
/// `ImageRenderer` exports a clean share image.
struct CollectionShareCardView: View {
    let snapshot: CollectionShareSnapshot
    var canvasWidth: CGFloat = AppTheme.Layout.collectionShareCardWidth
    var showsBackground: Bool = true

    private var scale: CGFloat { canvasWidth / AppTheme.Layout.collectionShareCardWidth }
    private var contentWidth: CGFloat {
        CollectionSharePosterLayout.contentWidth(cardWidth: canvasWidth, scale: scale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            hero
                .padding(.top, 18 * scale)
            hairline
                .padding(.top, 20 * scale)
            specList
                .padding(.top, 2 * scale)
            hairline
                .padding(.top, 2 * scale)
            footer
                .padding(.top, 18 * scale)
        }
        .padding(.horizontal, CollectionSharePosterLayout.horizontalPadding * scale)
        .padding(.top, 22 * scale)
        .padding(.bottom, 24 * scale)
        .frame(width: canvasWidth, alignment: .top)
        .background {
            if showsBackground {
                SharePosterBackdrop(background: snapshot.background)
            }
        }
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.collectionSharePosterRadius * scale, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.Layout.collectionSharePosterRadius * scale, style: .continuous)
                .strokeBorder(snapshot.background.hairline, lineWidth: 1)
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "collection-share-card")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            TimeBoxLockup(ink: snapshot.background.ink, markSize: AppTheme.Layout.collectionShareMark * scale)
                .accessibilityIdentifier("collection-share-brand")

            Spacer(minLength: AppTheme.Space.xs)

            Text(snapshot.stamp)
                .font(AppTheme.Typography.mono(size: 12 * scale, weight: .regular))
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(snapshot.background.muted)
                .accessibilityIdentifier("collection-share-stamp")
        }
        .frame(width: contentWidth, alignment: .leading)
    }

    @ViewBuilder
    private var hero: some View {
        if snapshot.watches.isEmpty {
            Text("Add a watch to share your collection.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(snapshot.background.muted)
                .frame(width: contentWidth, alignment: .center)
                .frame(minHeight: 180 * scale)
        } else if snapshot.watchCount == 1, let watch = snapshot.watches.first {
            shareArtwork(watch, size: AppTheme.Layout.collectionShareHeroArtwork * scale, featured: true)
                .frame(width: contentWidth)
                .frame(height: AppTheme.Layout.collectionShareHeroArtwork * scale)
        } else if CollectionShareGrid.usesFan(for: snapshot.watchCount) {
            fanHero
        } else {
            gridHero
        }
    }

    private var fanHero: some View {
        let watches = snapshot.watches
        let center = (watches.count == 2
            ? AppTheme.Layout.collectionSharePairArtwork
            : AppTheme.Layout.collectionShareTrioArtwork) * scale
        let flank = center * AppTheme.Layout.collectionShareFlankScale
        let overlap = flank * (watches.count == 2 ? 0.28 : 0.34)
        let fit = CollectionSharePosterLayout.fanFitScale(
            watchCount: watches.count,
            cardWidth: canvasWidth,
            scale: scale
        )
        return HStack(alignment: .bottom, spacing: -overlap * fit) {
            if watches.count == 2 {
                shareArtwork(watches[0], size: flank * fit, featured: false)
                    .offset(y: 10 * scale)
                shareArtwork(watches[1], size: center * fit, featured: true)
                    .zIndex(1)
            } else {
                shareArtwork(watches[0], size: flank * fit, featured: false)
                    .offset(y: 10 * scale)
                shareArtwork(watches[1], size: center * fit, featured: true)
                    .zIndex(1)
                shareArtwork(watches[2], size: flank * fit, featured: false)
                    .offset(y: 10 * scale)
            }
        }
        .frame(width: contentWidth)
        .frame(height: (center * fit) + 8 * scale)
    }

    private var gridHero: some View {
        let count = snapshot.watchCount
        let artwork = CollectionSharePosterLayout.gridArtwork(for: count) * scale
        return VStack(spacing: AppTheme.Layout.collectionShareGridRowGap * scale) {
            ForEach(Array(watchRows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: CollectionSharePosterLayout.gridSpacing(for: count) * scale) {
                    ForEach(row) { watch in
                        shareArtwork(watch, size: artwork, featured: false)
                    }
                }
            }
        }
        .frame(width: contentWidth)
        .frame(height: CollectionSharePosterLayout.gridHeroHeight(for: count) * scale)
    }

    @ViewBuilder
    private var specList: some View {
        if CollectionShareGrid.usesTwoColumnList(for: snapshot.watchCount) {
            twoColumnSpecList
        } else {
            singleColumnSpecList
        }
    }

    /// Reads left to right, in the same order as the hero rows.
    private var twoColumnSpecList: some View {
        let watches = snapshot.watches
        let gap = AppTheme.Layout.collectionShareListColumnGap * scale
        let cellWidth = (contentWidth - gap) / 2
        return VStack(spacing: 0) {
            ForEach(Array(stride(from: 0, to: watches.count, by: 2)), id: \.self) { start in
                HStack(alignment: .top, spacing: gap) {
                    ForEach(watches[start..<min(start + 2, watches.count)]) { watch in
                        compactSpec(watch)
                            .frame(width: cellWidth, alignment: .leading)
                    }
                }
                .padding(.vertical, 7 * scale)
                .frame(width: contentWidth, alignment: .leading)
                if start + 2 < watches.count {
                    hairline
                }
            }
        }
    }

    private func compactSpec(_ watch: CollectionShareWatch) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(watch.conciseTitle)
                .font(AppTheme.Typography.inter(size: 13 * scale, weight: .medium, relativeTo: .subheadline))
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(snapshot.background.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                Text(WatchNameFormatting.displayBrand(brand: watch.brand, model: watch.model))
                    .font(AppTheme.Typography.inter(size: 11 * scale, weight: .regular, relativeTo: .caption))
                    .foregroundStyle(snapshot.background.muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if !snapshot.hidesValues, let cents = watch.valueCents {
                    Text(CurrencyMath.formatUSD(cents: cents))
                        .font(AppTheme.Typography.mono(size: 12 * scale, weight: .medium))
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(snapshot.background.ink)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
    }

    private var singleColumnSpecList: some View {
        VStack(spacing: 0) {
            ForEach(Array(snapshot.watches.enumerated()), id: \.element.id) { index, watch in
                HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(watch.displayTitle)
                            .font(AppTheme.Typography.inter(size: 14 * scale, weight: .medium, relativeTo: .subheadline))
                            .tracking(AppTheme.Tracking.tight)
                            .foregroundStyle(snapshot.background.ink)
                            .lineLimit(1)
                        if let reference = watch.reference, !reference.isEmpty {
                            Text(reference)
                                .font(AppTheme.Typography.mono(size: 11 * scale, weight: .regular))
                                .monospacedDigit()
                                .tracking(AppTheme.Tracking.numeric)
                                .foregroundStyle(snapshot.background.muted)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: AppTheme.Space.xs)
                    if !snapshot.hidesValues, let cents = watch.valueCents {
                        Text(CurrencyMath.formatUSD(cents: cents))
                            .font(AppTheme.Typography.mono(size: 13 * scale, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(snapshot.background.ink)
                            .lineLimit(1)
                    }
                }
                .padding(.vertical, 9 * scale)
                .frame(width: contentWidth, alignment: .leading)
                if index < snapshot.watches.count - 1 {
                    hairline
                }
            }
        }
        .frame(width: contentWidth, alignment: .leading)
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.watchCountLabel)
                    .font(AppTheme.Typography.inter(size: 13 * scale, weight: .regular, relativeTo: .caption))
                    .foregroundStyle(snapshot.background.muted)
                    .accessibilityIdentifier("collection-share-count")
                if let more = snapshot.moreLabel {
                    Text(more)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(snapshot.background.muted)
                        .accessibilityIdentifier("collection-share-more")
                }
            }

            Spacer(minLength: AppTheme.Space.xs)

            if snapshot.showsTotal {
                Text(CurrencyMath.formatUSD(cents: snapshot.totalValueCents))
                    .font(AppTheme.Typography.mono(size: 22 * scale, weight: .semibold))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(snapshot.background.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("collection-share-value")
            }
        }
        .frame(width: contentWidth, alignment: .leading)
    }

    private var hairline: some View {
        Rectangle()
            .fill(snapshot.background.hairline)
            .frame(width: contentWidth, height: 1)
    }

    private func shareArtwork(_ watch: CollectionShareWatch, size: CGFloat, featured: Bool) -> some View {
        WatchArtworkView(
            brand: watch.brand,
            reference: watch.reference,
            picture: watch.picture,
            ownPhotoPath: watch.photoPath,
            size: size,
            presentation: .plain
        )
        .shadow(
            color: Color.black.opacity(snapshot.background.usesDarkInk ? 0.16 : 0.46),
            radius: (featured ? 18 : 12) * scale,
            y: (featured ? 10 : 7) * scale
        )
    }

    private var watchRows: [[CollectionShareWatch]] {
        var remaining = snapshot.watches[...]
        return CollectionShareGrid.rowSizes(for: snapshot.watchCount).map { size in
            defer { remaining = remaining.dropFirst(size) }
            return Array(remaining.prefix(size))
        }
    }
}

/// Studio lighting fill for the Story Poster card.
struct SharePosterBackdrop: View {
    let background: SharePosterBackground

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [background.canvas, background.mid, background.bottom],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [
                    background.spotlightCore,
                    background.spotlightMid,
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.30),
                startRadius: 8,
                endRadius: 260
            )
            LinearGradient(
                colors: [
                    Color.clear,
                    background.bottom.opacity(background.usesDarkInk ? 0.18 : 0.55)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0.48),
                endPoint: .bottom
            )
        }
    }
}

/// TimeBox cube mark plus wordmark. Uses the bundled Soft Tuck cube.
struct TimeBoxLockup: View {
    var ink: Color
    var markSize: CGFloat = 28

    var body: some View {
        HStack(spacing: 8) {
            TimeBoxMark(ink: ink, size: markSize)
            Text("TimeBox")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("TimeBox")
    }
}

struct TimeBoxMark: View {
    var ink: Color
    var size: CGFloat

    var body: some View {
        Image("LaunchLogo")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Full-screen share studio: live poster, hide-values, editor, and Share CTA.
struct CollectionShareStudioView: View {
    let collectionWatches: [CollectionShareWatch]
    @Binding var config: SharePosterConfig
    var shareImage: UIImage?
    var locksValues: Bool = false
    var onShare: () -> Void
    var onClose: () -> Void

    @State private var showEditor = false

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer(minLength: 0)
                    Button {
                        Haptics.lightImpact()
                        onClose()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(chromeInk)
                            .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityLabel("Close")
                    .accessibilityIdentifier("collection-share-close")
                }
                .padding(.top, AppTheme.Space.xs)
                .padding(.trailing, AppTheme.Space.xs)

                posterPreview
                editorBar
                shareAction
                    .padding(.horizontal, AppTheme.Layout.collectionSharePosterInset)
                    .padding(.bottom, AppTheme.Space.md)
            }
        }
        .customPopup(
            isPresented: $showEditor,
            style: .card,
            accessibilityID: "collection-share-editor",
            closeAccessibilityID: "collection-share-editor-close"
        ) {
            CollectionShareWatchEditor(watches: collectionWatches, config: $config)
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "collection-share-studio")
        }
    }

    private var liveSnapshot: CollectionShareSnapshot {
        let featured = config.featuredWatches(from: collectionWatches)
        return CollectionShareSnapshot(
            watches: featured,
            collectionWatchCount: collectionWatches.count,
            totalValueCents: featured.reduce(0) { $0 + ($1.valueCents ?? 0) },
            hidesValues: config.hidesValues || locksValues,
            background: config.background,
            stamp: CollectionShareSnapshot.stampLabel()
        )
    }

    private var chromeInk: Color { Color.white }

    private var posterPreview: some View {
        GeometryReader { proxy in
            let maxWidth = max(0, proxy.size.width)
            let cardWidth = AppTheme.Layout.collectionShareCardWidth
            let estimatedHeight = CollectionSharePosterLayout.estimatedHeight(for: liveSnapshot)
            let scale = min(
                maxWidth / cardWidth,
                proxy.size.height / max(1, estimatedHeight)
            )
            CollectionShareCardView(
                snapshot: liveSnapshot,
                canvasWidth: cardWidth,
                showsBackground: true
            )
            .scaleEffect(scale, anchor: .center)
            .frame(
                width: cardWidth * scale,
                height: estimatedHeight * scale
            )
            .shadow(color: Color.black.opacity(0.45), radius: 28, y: 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .allowsHitTesting(false)
        }
        .padding(.horizontal, AppTheme.Layout.collectionSharePosterInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private var editorBar: some View {
        VStack(spacing: AppTheme.Space.sm) {
            HStack(spacing: AppTheme.Space.xs) {
                hideValuesPill
                editWatchesButton
                Spacer(minLength: 0)
            }

            HStack(spacing: AppTheme.Space.sm) {
                Spacer(minLength: 0)
                ForEach(SharePosterBackground.allCases) { theme in
                    Button {
                        Haptics.selection()
                        config.background = theme
                    } label: {
                        Circle()
                            .fill(theme.swatch)
                            .frame(width: 28, height: 28)
                            .overlay {
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                            }
                            .overlay {
                                if config.background == theme {
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: 2)
                                        .padding(-4)
                                }
                            }
                            .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityLabel(theme.title)
                    .accessibilityIdentifier(theme.accessibilityID)
                    .accessibilityAddTraits(config.background == theme ? [.isSelected] : [])
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.sm)
        .padding(.bottom, AppTheme.Space.xs)
    }

    private var hideValuesPill: some View {
        Button {
            guard !locksValues else { return }
            Haptics.selection()
            var next = config
            next.hidesValues.toggle()
            config = next
        } label: {
            HStack(spacing: 6) {
                Image(systemName: valuesHidden ? "eye" : "eye.slash")
                    .font(.system(size: 13, weight: .medium))
                    .offset(ButtonGlyph.opticalOffset(for: valuesHidden ? "eye" : "eye.slash"))
                Text(valuesHidden ? "Show values" : "Hide values")
                    .font(AppTheme.Typography.hairlineGhostCompact)
            }
            .foregroundStyle(chromeInk)
            .padding(.horizontal, 12)
            .frame(minHeight: AppTheme.HairlineGhost.compactHeight)
            .frame(minHeight: AppTheme.TapTarget.minimum)
        }
        .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true, ink: chromeInk))
        .disabled(locksValues)
        .opacity(locksValues ? AppTheme.FlatButton.disabledOpacity : 1)
        .accessibilityIdentifier("collection-share-privacy")
        .accessibilityLabel(valuesHidden ? "Show values" : "Hide values")
        .accessibilityAddTraits(.isButton)
    }

    private var valuesHidden: Bool { config.hidesValues || locksValues }

    private var editWatchesButton: some View {
        Button {
            Haptics.lightImpact()
            showEditor = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 13, weight: .medium))
                Text("Edit")
                    .font(AppTheme.Typography.hairlineGhostCompact)
            }
            .foregroundStyle(chromeInk)
            .padding(.horizontal, 12)
            .frame(minHeight: AppTheme.HairlineGhost.compactHeight)
            .frame(minHeight: AppTheme.TapTarget.minimum)
        }
        .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true, ink: chromeInk))
        .accessibilityIdentifier("collection-share-edit")
        .accessibilityLabel("Edit watches")
    }

    @ViewBuilder
    private var shareAction: some View {
        if let shareImage {
            ShareLink(
                item: Image(uiImage: shareImage),
                preview: SharePreview("TimeBox collection", image: Image(uiImage: shareImage))
            ) {
                shareCTALabel
            }
            .buttonStyle(QuietButtonStyle())
            .simultaneousGesture(TapGesture().onEnded {
                Haptics.mediumImpact()
                onShare()
            })
            .accessibilityIdentifier("collection-share-action")
            .accessibilityLabel("Share")
        } else {
            shareCTALabel
                .opacity(0.45)
                .accessibilityIdentifier("collection-share-action")
        }
    }

    private var shareCTALabel: some View {
        HStack(spacing: 8) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 16, weight: .semibold))
                .offset(ButtonGlyph.opticalOffset(for: "square.and.arrow.up"))
            Text("Share")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
        }
        .foregroundStyle(Color.black)
        .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.sharePosterAction)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.collectionShareCTARadius, style: .continuous))
    }
}

/// Compact editor for poster order and the 12-watch feature cap.
struct CollectionShareWatchEditor: View {
    let watches: [CollectionShareWatch]
    @Binding var config: SharePosterConfig

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack {
                Text("Edit watches")
                    .font(AppTheme.Typography.headline)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer()
                Text(config.selectionLabel)
                    .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier("collection-share-selection-count")
            }

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(config.orderedWatches(from: watches).enumerated()), id: \.element.id) { index, watch in
                        editorRow(watch, index: index)
                        if index < watches.count - 1 {
                            HairlineDivider()
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 360)
        }
    }

    private func editorRow(_ watch: CollectionShareWatch, index: Int) -> some View {
        let featured = config.isFeatured(watch.id)
        return HStack(spacing: AppTheme.Space.sm) {
            Button {
                Haptics.selection()
                config.toggleFeatured(watch.id)
            } label: {
                Image(systemName: featured ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(featured ? AppTheme.Color.buttonFill : AppTheme.Color.textTertiary)
                    .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
            }
            .buttonStyle(QuietButtonStyle())
            .disabled(!featured && !config.canFeature(watch.id))
            .accessibilityLabel(featured ? "Remove \(watch.displayTitle) from poster" : "Feature \(watch.displayTitle)")
            .accessibilityIdentifier("collection-share-feature-\(watch.brand ?? "watch")")

            VStack(alignment: .leading, spacing: 1) {
                Text(watch.displayTitle)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                if let reference = watch.reference, !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.watchRowReference)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 0) {
                Button {
                    Haptics.selection()
                    config.moveUp(watch.id)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(index == 0 ? AppTheme.Color.textTertiary : AppTheme.Color.textPrimary)
                        .frame(width: AppTheme.TapTarget.minimum, height: 28)
                }
                .buttonStyle(QuietButtonStyle())
                .disabled(index == 0)
                .accessibilityLabel("Move \(watch.displayTitle) up")

                Button {
                    Haptics.selection()
                    config.moveDown(watch.id)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(index == watches.count - 1 ? AppTheme.Color.textTertiary : AppTheme.Color.textPrimary)
                        .frame(width: AppTheme.TapTarget.minimum, height: 28)
                }
                .buttonStyle(QuietButtonStyle())
                .disabled(index == watches.count - 1)
                .accessibilityLabel("Move \(watch.displayTitle) down")
            }
        }
        .padding(.vertical, 4)
    }
}
