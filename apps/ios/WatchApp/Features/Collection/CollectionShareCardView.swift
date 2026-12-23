import SwiftUI
import UIKit

/// Full-bleed TimeBox story poster. Editor chrome stays off this view so
/// `ImageRenderer` exports a clean share image.
struct CollectionShareCardView: View {
    let snapshot: CollectionShareSnapshot
    var canvasWidth: CGFloat = AppTheme.Layout.collectionShareCardWidth
    var canvasHeight: CGFloat = AppTheme.Layout.collectionSharePosterHeight
    /// Live full-screen preview sits on the studio backdrop. Export keeps the poster fill.
    var showsBackground: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
            header
            hero
            specList
            Spacer(minLength: AppTheme.Space.md)
            footer
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.xl)
        .padding(.bottom, AppTheme.Space.xl)
        .frame(width: canvasWidth, height: canvasHeight, alignment: .top)
        .background {
            if showsBackground {
                posterBackground
            }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "collection-share-card")
        }
    }

    private var posterBackground: some View {
        SharePosterBackdrop(background: snapshot.background)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            TimeBoxLockup(ink: snapshot.background.ink, markSize: AppTheme.Layout.collectionShareMark)
                .accessibilityIdentifier("collection-share-brand")

            Spacer(minLength: AppTheme.Space.xs)

            Text(snapshot.stamp)
                .font(AppTheme.Typography.caption)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(snapshot.background.muted)
                .padding(.trailing, 28)
                .accessibilityIdentifier("collection-share-stamp")
        }
    }

    @ViewBuilder
    private var hero: some View {
        if snapshot.watches.isEmpty {
            Text("Add a watch to share your collection.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(snapshot.background.muted)
                .frame(maxWidth: .infinity, minHeight: 180, alignment: .center)
        } else if snapshot.watchCount == 1, let watch = snapshot.watches.first {
            WatchArtworkView(
                style: watch.artworkStyle,
                reference: watch.reference,
                brand: watch.brand,
                model: watch.model,
                watchName: watch.displayTitle,
                size: AppTheme.Layout.collectionShareHeroArtwork,
                presentation: .plain
            )
            .frame(maxWidth: .infinity)
            .frame(height: AppTheme.Layout.collectionShareHeroArtwork)
        } else if CollectionShareGrid.usesFan(for: snapshot.watchCount) {
            fanHero
        } else {
            twoRowHero
        }
    }

    private var fanHero: some View {
        let watches = snapshot.watches
        return ZStack {
            if watches.count == 2 {
                shareArtwork(watches[0], size: AppTheme.Layout.collectionSharePairArtwork)
                    .offset(x: -52, y: 10)
                    .opacity(0.92)
                shareArtwork(watches[1], size: AppTheme.Layout.collectionSharePairArtwork)
                    .offset(x: 52, y: 10)
                    .opacity(0.92)
            } else if watches.count >= 3 {
                shareArtwork(watches[0], size: AppTheme.Layout.collectionShareTrioArtwork - 12)
                    .offset(x: -78, y: 16)
                    .opacity(0.88)
                shareArtwork(watches[2], size: AppTheme.Layout.collectionShareTrioArtwork - 12)
                    .offset(x: 78, y: 16)
                    .opacity(0.88)
                shareArtwork(watches[1], size: AppTheme.Layout.collectionShareTrioArtwork)
                    .offset(y: -4)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 208)
    }

    private var twoRowHero: some View {
        let columns = CollectionShareGrid.columnCount(for: snapshot.watchCount)
        let artwork = AppTheme.Layout.collectionShareGridArtwork
        return VStack(spacing: AppTheme.Space.xs) {
            ForEach(Array(watchRows(columns: columns).enumerated()), id: \.offset) { _, row in
                HStack(spacing: AppTheme.Space.xs) {
                    ForEach(row) { watch in
                        shareArtwork(watch, size: artwork)
                            .frame(maxWidth: .infinity)
                    }
                    if row.count < columns {
                        ForEach(0..<(columns - row.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 196)
    }

    private var specList: some View {
        VStack(spacing: 12) {
            ForEach(snapshot.watches) { watch in
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(watch.displayTitle)
                            .font(AppTheme.Typography.callout)
                            .tracking(AppTheme.Tracking.tight)
                            .foregroundStyle(snapshot.background.ink)
                            .lineLimit(1)
                        if let reference = watch.reference, !reference.isEmpty {
                            Text(reference)
                                .font(AppTheme.Typography.watchRowReference)
                                .monospacedDigit()
                                .tracking(AppTheme.Tracking.numeric)
                                .foregroundStyle(snapshot.background.muted)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: AppTheme.Space.xs)
                    if !snapshot.hidesValues {
                        Text(CurrencyMath.formatUSD(cents: watch.valueCents))
                            .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(snapshot.background.ink)
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private var footer: some View {
        HStack(alignment: .lastTextBaseline, spacing: AppTheme.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.watchCountLabel)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(snapshot.background.ink)
                    .accessibilityIdentifier("collection-share-count")
                if let more = snapshot.moreLabel {
                    Text(more)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(snapshot.background.muted)
                        .accessibilityIdentifier("collection-share-more")
                }
            }

            Spacer(minLength: AppTheme.Space.xs)

            if !snapshot.hidesValues {
                Text(CurrencyMath.formatUSD(cents: snapshot.totalValueCents))
                    .font(AppTheme.Typography.money)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(snapshot.background.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("collection-share-value")
            }
        }
    }

    private func shareArtwork(_ watch: CollectionShareWatch, size: CGFloat) -> some View {
        WatchArtworkView(
            style: watch.artworkStyle,
            reference: watch.reference,
            brand: watch.brand,
            model: watch.model,
            watchName: watch.displayTitle,
            size: size,
            presentation: .plain
        )
    }

    private func watchRows(columns: Int) -> [[CollectionShareWatch]] {
        stride(from: 0, to: snapshot.watches.count, by: columns).map { start in
            Array(snapshot.watches[start..<min(start + columns, snapshot.watches.count)])
        }
    }
}

/// Full-screen studio wash used by the live share preview and matching export fill.
struct SharePosterBackdrop: View {
    let background: SharePosterBackground

    var body: some View {
        ZStack {
            background.canvas
            RadialGradient(
                colors: [
                    background.highlight.opacity(0.55),
                    background.canvas.opacity(0.08),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 18,
                endRadius: 240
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
    var onShare: () -> Void
    var onClose: () -> Void

    @State private var showEditor = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SharePosterBackdrop(background: config.background)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                posterPreview
                editorBar
                    .zIndex(2)
                shareAction
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.bottom, AppTheme.Space.md)
                    .zIndex(2)
            }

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
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityLabel("Close")
            .accessibilityIdentifier("collection-share-close")
            .padding(.top, AppTheme.Space.xs)
            .padding(.trailing, AppTheme.Space.xs)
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
            totalValueCents: featured.reduce(0) { $0 + $1.valueCents },
            hidesValues: config.hidesValues,
            background: config.background,
            stamp: CollectionShareSnapshot.stampLabel()
        )
    }

    private var chromeInk: Color {
        config.background.usesDarkInk ? Color.black : Color.white
    }

    private var posterPreview: some View {
        GeometryReader { proxy in
            let scale = min(
                proxy.size.width / AppTheme.Layout.collectionShareCardWidth,
                proxy.size.height / AppTheme.Layout.collectionSharePosterHeight
            )
            CollectionShareCardView(
                snapshot: liveSnapshot,
                canvasWidth: AppTheme.Layout.collectionShareCardWidth,
                canvasHeight: AppTheme.Layout.collectionSharePosterHeight,
                showsBackground: false
            )
            .scaleEffect(scale, anchor: .top)
            .frame(
                width: AppTheme.Layout.collectionShareCardWidth * scale,
                height: AppTheme.Layout.collectionSharePosterHeight * scale,
                alignment: .top
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            .allowsHitTesting(false)
        }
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

            HStack(spacing: AppTheme.Space.xs) {
                ForEach(SharePosterBackground.allCases) { theme in
                    Button {
                        Haptics.selection()
                        config.background = theme
                    } label: {
                        Circle()
                            .fill(theme.swatch)
                            .frame(width: 22, height: 22)
                            .overlay {
                                Circle()
                                    .strokeBorder(
                                        config.background == theme ? chromeInk : chromeInk.opacity(0.28),
                                        lineWidth: config.background == theme ? 2 : 1
                                    )
                            }
                            .frame(width: AppTheme.TapTarget.minimum, height: 36)
                    }
                    .buttonStyle(SoftEnamelTextButtonStyle())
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
            Haptics.selection()
            var next = config
            next.hidesValues.toggle()
            config = next
        } label: {
            HStack(spacing: 6) {
                Image(systemName: config.hidesValues ? "eye" : "eye.slash")
                    .font(.system(size: 13, weight: .medium))
                    .offset(SoftEnamelGlyph.opticalOffset(for: config.hidesValues ? "eye" : "eye.slash"))
                Text(config.hidesValues ? "Show values" : "Hide values")
                    .font(AppTheme.Typography.hairlineGhostCompact)
            }
            .foregroundStyle(chromeInk)
            .padding(.horizontal, 12)
            .frame(minHeight: AppTheme.HairlineGhost.compactHeight)
            .frame(minHeight: AppTheme.TapTarget.minimum)
        }
        .buttonStyle(HairlineGhostButtonStyle(shape: .capsule, expandsHitTarget: true, ink: chromeInk))
        .accessibilityIdentifier("collection-share-privacy")
        .accessibilityLabel(config.hidesValues ? "Show values" : "Hide values")
        .accessibilityAddTraits(.isButton)
    }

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
            .buttonStyle(SoftEnamelTextButtonStyle())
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
                .offset(SoftEnamelGlyph.opticalOffset(for: "square.and.arrow.up"))
            Text("Share")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
        }
        .foregroundStyle(Color.black)
        .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.sharePosterAction)
        .background(Color.white)
        .clipShape(Capsule())
    }
}

/// Compact editor for poster order and the 6-watch feature cap.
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
            .buttonStyle(SoftEnamelTextButtonStyle())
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
                .buttonStyle(SoftEnamelTextButtonStyle())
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
                .buttonStyle(SoftEnamelTextButtonStyle())
                .disabled(index == watches.count - 1)
                .accessibilityLabel("Move \(watch.displayTitle) down")
            }
        }
        .padding(.vertical, 4)
    }
}
