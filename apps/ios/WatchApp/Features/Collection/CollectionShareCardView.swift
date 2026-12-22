import SwiftUI
import UIKit

/// High-craft shareable Collection card. TimeBox branding only.
struct CollectionShareCardView: View {
    let snapshot: CollectionShareSnapshot
    var canvasWidth: CGFloat = AppTheme.Layout.collectionShareCardWidth

    var body: some View {
        VStack(alignment: .center, spacing: AppTheme.Space.sm) {
            header
            watchGrid
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(width: canvasWidth, alignment: .center)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "collection-share-card")
        }
    }

    private var cardBackground: some View {
        ZStack {
            AppTheme.Color.surface
            RadialGradient(
                colors: [
                    AppTheme.Color.accent.opacity(0.16),
                    AppTheme.Color.emerald.opacity(0.06),
                    Color.clear
                ],
                center: .top,
                startRadius: 8,
                endRadius: 220
            )
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
            Text("TimeBox")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.accent)
                .accessibilityIdentifier("collection-share-brand")

            Spacer(minLength: AppTheme.Space.xs)

            if snapshot.hidesValues {
                Text(snapshot.watchCountLabel)
                    .font(AppTheme.Typography.mono(size: 15, weight: .medium))
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(1)
                    .accessibilityIdentifier("collection-share-count")
            } else {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(CurrencyMath.formatUSD(cents: snapshot.totalValueCents))
                        .font(AppTheme.Typography.moneyPaywall)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityIdentifier("collection-share-value")

                    Text(snapshot.watchCountLabel)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("collection-share-count")
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var watchGrid: some View {
        if snapshot.watches.isEmpty {
            Text("Add a watch to share your collection.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, AppTheme.Space.sm)
        } else {
            let columns = CollectionShareGrid.columnCount(for: snapshot.watchCount)
            let artwork = artworkSize(for: snapshot.watchCount)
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

    private func artworkSize(for watchCount: Int) -> CGFloat {
        switch watchCount {
        case 0, 1:
            return AppTheme.Layout.collectionShareHeroArtwork
        case 2:
            return AppTheme.Layout.collectionSharePairArtwork
        case 3:
            return AppTheme.Layout.collectionShareTrioArtwork
        default:
            return watchCount > 6
                ? AppTheme.Layout.collectionShareGridArtwork - 12
                : AppTheme.Layout.collectionShareGridArtwork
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
                .multilineTextAlignment(.center)
            if !snapshot.hidesValues {
                Text(CurrencyMath.formatUSD(cents: watch.valueCents))
                    .font(AppTheme.Typography.mono(size: 12, weight: .medium))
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
        VStack(spacing: AppTheme.Space.sm) {
            CollectionShareCardView(
                snapshot: snapshot,
                canvasWidth: AppTheme.Layout.collectionShareCardWidth - 8
            )
            .frame(maxWidth: .infinity)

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
