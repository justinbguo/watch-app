import SwiftUI
import UIKit

/// High-craft shareable Collection card. TimeBox branding only.
struct CollectionShareCardView: View {
    let snapshot: CollectionShareSnapshot
    var canvasWidth: CGFloat = AppTheme.Layout.collectionShareCardWidth

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            header
            watchGrid
            footer
        }
        .padding(AppTheme.Space.md)
        .frame(width: canvasWidth, alignment: .leading)
        .background(AppTheme.Color.surface)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("collection-share-card")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text("TimeBox")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.accent)
                .accessibilityIdentifier("collection-share-brand")

            if snapshot.hidesValues {
                Text(snapshot.watchCountLabel)
                    .font(AppTheme.Typography.money)
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("collection-share-count")
            } else {
                Text(CurrencyMath.formatUSD(cents: snapshot.totalValueCents))
                    .font(AppTheme.Typography.money)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.hero)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("collection-share-value")

                Text(snapshot.watchCountLabel)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .accessibilityIdentifier("collection-share-count")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var watchGrid: some View {
        if snapshot.watches.isEmpty {
            Text("Add a watch to share your collection.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, AppTheme.Space.md)
        } else {
            let columns = CollectionShareGrid.columnCount(for: snapshot.watchCount)
            let artwork = artworkSize(columns: columns)
            // ImageRenderer skips lazy grids, so the share card uses an eager stack.
            VStack(spacing: AppTheme.Space.sm) {
                ForEach(Array(watchRows(columns: columns).enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: AppTheme.Space.xs) {
                        ForEach(row) { watch in
                            shareWatchCell(watch, columns: columns, artwork: artwork)
                        }
                        if row.count < columns {
                            ForEach(0..<(columns - row.count), id: \.self) { _ in
                                Color.clear.frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }

    private var footer: some View {
        Text("Collection")
            .font(AppTheme.Typography.caption)
            .foregroundStyle(AppTheme.Color.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func artworkSize(columns: Int) -> CGFloat {
        switch columns {
        case 1: return 148
        case 2: return 108
        default: return snapshot.watchCount > 6 ? 72 : 84
        }
    }

    private func watchRows(columns: Int) -> [[CollectionShareWatch]] {
        stride(from: 0, to: snapshot.watches.count, by: columns).map { start in
            Array(snapshot.watches[start..<min(start + columns, snapshot.watches.count)])
        }
    }

    private func shareWatchCell(_ watch: CollectionShareWatch, columns: Int, artwork: CGFloat) -> some View {
        VStack(spacing: AppTheme.Space.xxs) {
            WatchArtworkView(
                style: watch.artworkStyle,
                reference: watch.reference,
                brand: watch.brand,
                model: watch.model,
                watchName: watch.displayTitle,
                size: artwork,
                presentation: .plain
            )
            Text(columns == 1 ? watch.displayTitle : watch.conciseTitle)
                .font(AppTheme.Typography.captionEmphasis)
                .tracking(AppTheme.Tracking.tight)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !snapshot.hidesValues {
                Text(CurrencyMath.formatUSD(cents: watch.valueCents))
                    .font(AppTheme.Typography.mono(size: 11, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Pop-up body: share card, privacy toggle, and Share action.
struct CollectionSharePopupContent: View {
    let snapshot: CollectionShareSnapshot
    @Binding var hidesValues: Bool
    var shareImage: UIImage?
    var onShare: () -> Void

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            ScrollView {
                CollectionShareCardView(snapshot: snapshot, canvasWidth: AppTheme.Layout.collectionShareCardWidth - 8)
                    .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: AppTheme.Layout.collectionSharePreviewMaxHeight)

            privacyToggle

            shareAction
        }
    }

    private var privacyToggle: some View {
        Button {
            Haptics.selection()
            hidesValues.toggle()
        } label: {
            SoftEnamelLabel(
                content: .iconAndText(
                    icon: hidesValues ? "eye" : "eye.slash",
                    title: hidesValues ? "Show values" : "Hide values"
                ),
                size: .primary,
                kind: .porcelain
            )
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button)
        }
        .buttonStyle(SoftEnamelButtonStyle(kind: .porcelain, shape: .roundedRect(AppTheme.Radius.md)))
        .accessibilityIdentifier("collection-share-privacy")
        .accessibilityLabel(hidesValues ? "Show values" : "Hide values")
    }

    @ViewBuilder
    private var shareAction: some View {
        if let shareImage {
            ShareLink(
                item: Image(uiImage: shareImage),
                preview: SharePreview("TimeBox collection", image: Image(uiImage: shareImage))
            ) {
                SoftEnamelLabel(
                    content: .iconAndText(icon: "square.and.arrow.up", title: "Share"),
                    size: .primary,
                    kind: .emerald
                )
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button)
            }
            .buttonStyle(SoftEnamelButtonStyle(kind: .emerald, shape: .roundedRect(AppTheme.Radius.md)))
            .simultaneousGesture(TapGesture().onEnded {
                Haptics.mediumImpact()
                onShare()
            })
            .accessibilityIdentifier("collection-share-action")
            .accessibilityLabel("Share")
        } else {
            PrimaryButton(
                title: "Share",
                systemImage: "square.and.arrow.up",
                accessibilityID: "collection-share-action",
                isEnabled: false
            ) {}
        }
    }
}
