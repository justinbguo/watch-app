import SwiftUI
import UIKit

/// 9:16 Story Poster card. Used on-screen and by `CollectionShareRenderer`.
struct SharePosterCard: View {
    let snapshot: CollectionShareSnapshot
    var canvasSize: CGSize = CGSize(
        width: AppTheme.Layout.collectionShareCardWidth,
        height: AppTheme.Layout.collectionSharePosterHeight
    )

    private var colorway: CollectionShareColorway { snapshot.colorway }
    private var scale: CGFloat { canvasSize.width / AppTheme.Layout.collectionShareCardWidth }

    var body: some View {
        ZStack {
            studioBackground
            VStack(alignment: .leading, spacing: 0) {
                header
                heroCluster
                    .padding(.top, 18 * scale)
                    .frame(maxWidth: .infinity)
                hairline
                    .padding(.top, 16 * scale)
                watchList
                    .padding(.top, 2 * scale)
                hairline
                    .padding(.top, 2 * scale)
                footer
                    .padding(.top, 18 * scale)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22 * scale)
            .padding(.top, 22 * scale)
            .padding(.bottom, 20 * scale)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Layout.collectionSharePosterRadius * scale, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.Layout.collectionSharePosterRadius * scale, style: .continuous)
                .strokeBorder(colorway.hairline, lineWidth: 1)
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "collection-share-card")
        }
    }

    private var studioBackground: some View {
        ZStack {
            LinearGradient(
                colors: [colorway.studioTop, colorway.studioMid, colorway.studioBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [
                    colorway.spotlightCore,
                    colorway.spotlightMid,
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.30),
                startRadius: 8 * scale,
                endRadius: 250 * scale
            )
            LinearGradient(
                colors: [
                    Color.clear,
                    colorway.studioBottom.opacity(colorway.isLight ? 0.18 : 0.55)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0.48),
                endPoint: .bottom
            )
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8 * scale) {
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 22 * scale, height: 22 * scale)
                .accessibilityHidden(true)

            Text("TimeBox")
                .font(AppTheme.Typography.helvetica(size: 17 * scale, weight: .semibold, relativeTo: .headline))
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(colorway.ink)
                .accessibilityIdentifier("collection-share-brand")

            Spacer(minLength: 8 * scale)

            Text(snapshot.monthYearLabel)
                .font(AppTheme.Typography.mono(size: 12 * scale, weight: .regular))
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(colorway.mutedInk)
                .accessibilityIdentifier("collection-share-date")
        }
    }

    @ViewBuilder
    private var heroCluster: some View {
        if snapshot.watches.isEmpty {
            Text("Add a watch to share your collection.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(colorway.mutedInk)
                .frame(maxWidth: .infinity, minHeight: 180 * scale)
        } else {
            let count = snapshot.watchCount
            let center = CollectionSharePosterLayout.centerArtwork(for: count, canvasWidth: canvasSize.width)
            let flank = CollectionSharePosterLayout.flankArtwork(for: count, canvasWidth: canvasSize.width)
            let overlap = CollectionSharePosterLayout.overlap(for: count, canvasWidth: canvasSize.width)
            let featured = Array(snapshot.watches.prefix(min(count, 6)))

            let rawWidth = clusterWidth(count: featured.count, center: center, flank: flank, overlap: overlap)
            let available = canvasSize.width - (44 * scale)
            let fit = rawWidth > 0 ? min(1, available / rawWidth) : 1

            HStack(alignment: .bottom, spacing: -overlap * fit) {
                ForEach(Array(featured.enumerated()), id: \.element.id) { index, watch in
                    let isCenter = featured.count == 1 || index == featured.count / 2
                    let size = (isCenter ? center : flank) * fit
                    WatchArtworkView(
                        style: watch.artworkStyle,
                        reference: watch.reference,
                        brand: watch.brand,
                        model: watch.model,
                        watchName: watch.displayTitle,
                        size: size,
                        presentation: .plain
                    )
                    .shadow(
                        color: Color.black.opacity(colorway.isLight ? 0.16 : 0.46),
                        radius: (isCenter ? 18 : 12) * scale,
                        y: (isCenter ? 10 : 7) * scale
                    )
                    .offset(y: isCenter ? 0 : 10 * scale)
                    .zIndex(isCenter ? 2 : 1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: (center * fit) + 8 * scale)
        }
    }

    private func clusterWidth(count: Int, center: CGFloat, flank: CGFloat, overlap: CGFloat) -> CGFloat {
        guard count > 1 else { return center }
        let flankCount = CGFloat(count - 1)
        return center + (flankCount * flank) - (flankCount * overlap)
    }

    private var hairline: some View {
        Rectangle()
            .fill(colorway.hairline)
            .frame(height: 1)
    }

    private var watchList: some View {
        VStack(spacing: 0) {
            ForEach(Array(snapshot.watches.enumerated()), id: \.element.id) { index, watch in
                shareWatchRow(watch)
                if index < snapshot.watches.count - 1 {
                    hairline
                }
            }
        }
    }

    private func shareWatchRow(_ watch: CollectionShareWatch) -> some View {
        HStack(alignment: .center, spacing: 10 * scale) {
            VStack(alignment: .leading, spacing: 2 * scale) {
                Text(watch.displayTitle)
                    .font(AppTheme.Typography.helvetica(size: 14 * scale, weight: .semibold, relativeTo: .subheadline))
                    .tracking(AppTheme.Tracking.tight)
                    .foregroundStyle(colorway.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let reference = watch.reference, !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 11 * scale, weight: .regular))
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(colorway.mutedInk)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8 * scale)
            if !snapshot.hidesValues {
                Text(CurrencyMath.formatUSD(cents: watch.valueCents))
                    .font(AppTheme.Typography.mono(size: 13 * scale, weight: .medium))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(colorway.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .padding(.vertical, 9 * scale)
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8 * scale) {
            Text(snapshot.watchCountLabel)
                .font(AppTheme.Typography.helvetica(size: 13 * scale, weight: .regular, relativeTo: .caption))
                .foregroundStyle(colorway.mutedInk)
                .accessibilityIdentifier("collection-share-count")

            Spacer(minLength: 8 * scale)

            if snapshot.hidesValues {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
            } else {
                Text(CurrencyMath.formatUSD(cents: snapshot.totalValueCents))
                    .font(AppTheme.Typography.mono(size: 22 * scale, weight: .semibold))
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.numeric)
                    .foregroundStyle(colorway.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("collection-share-value")
            }
        }
    }
}

/// Compatibility alias used by older share-card call sites.
struct CollectionShareCardView: View {
    let snapshot: CollectionShareSnapshot
    var canvasWidth: CGFloat = AppTheme.Layout.collectionShareCardWidth

    var body: some View {
        SharePosterCard(
            snapshot: snapshot,
            canvasSize: CGSize(
                width: canvasWidth,
                height: canvasWidth * (AppTheme.Layout.collectionSharePosterHeight / AppTheme.Layout.collectionShareCardWidth)
            )
        )
    }
}

/// Full-screen Story Poster share canvas. Pure black stage, floating 9:16 card,
/// and compact Hairline Ghost controls under the poster.
struct ShareCollectionView: View {
    let watches: [Watch]
    let valuations: [WatchValuation]
    var onShare: () -> Void

    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var hidesValues = false
    @State private var colorway: CollectionShareColorway = .obsidian
    @State private var selectedIDs: [UUID] = []
    @State private var shareImage: UIImage?
    @State private var showEditor = false
    @State private var capturedAt = Date()

    var body: some View {
        GeometryReader { proxy in
            let posterSize = posterSize(in: proxy.size)
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: AppTheme.Space.sm)
                SharePosterCard(snapshot: snapshot, canvasSize: posterSize)
                    .shadow(color: Color.black.opacity(0.45), radius: 28, y: 16)
                Spacer(minLength: AppTheme.Space.md)
                controls
            }
            .padding(.horizontal, AppTheme.Layout.collectionSharePosterInset)
            .padding(.bottom, AppTheme.Space.sm)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(AppTheme.SharePoster.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            if selectedIDs.isEmpty {
                selectedIDs = Array(watches.prefix(AppTheme.Layout.collectionShareMaxWatches).map(\.id))
            }
            refreshShareImage()
        }
        .onChange(of: hidesValues) { _, _ in refreshShareImage() }
        .onChange(of: colorway) { _, _ in refreshShareImage() }
        .onChange(of: selectedIDs) { _, _ in refreshShareImage() }
        .customPopup(
            isPresented: $showEditor,
            accessibilityID: "collection-share-edit-popup",
            closeAccessibilityID: "collection-share-edit-close"
        ) {
            SharePosterEditView(
                watches: watches,
                selectedIDs: $selectedIDs
            )
        }
    }

    private var snapshot: CollectionShareSnapshot {
        CollectionShareSnapshot.make(
            watches: watches,
            valuations: valuations,
            hidesValues: hidesValues,
            colorway: colorway,
            capturedAt: capturedAt,
            selectedIDs: selectedIDs.isEmpty ? nil : selectedIDs
        )
    }

    private var topBar: some View {
        HStack {
            Spacer(minLength: 0)
            CloseIconButton(
                accessibilityID: "collection-share-close",
                foreground: .white
            ) {
                WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
            }
        }
        .padding(.top, AppTheme.Space.xs)
    }

    private var controls: some View {
        VStack(spacing: AppTheme.Space.sm) {
            HStack(spacing: AppTheme.Space.xs) {
                ShareHairlineGhostButton(
                    icon: hidesValues ? "eye" : "eye.slash",
                    title: hidesValues ? "Show values" : "Hide values",
                    accessibilityID: "collection-share-privacy",
                    accessibilityLabel: hidesValues ? "Show values" : "Hide values"
                ) {
                    Haptics.selection()
                    hidesValues.toggle()
                }

                ShareHairlineGhostButton(
                    icon: "pencil",
                    title: "Edit",
                    accessibilityID: "collection-share-edit",
                    accessibilityLabel: "Edit"
                ) {
                    Haptics.lightImpact()
                    showEditor = true
                }
            }

            HStack(spacing: AppTheme.Space.sm) {
                ForEach(CollectionShareColorway.allCases) { option in
                    Button {
                        Haptics.selection()
                        colorway = option
                    } label: {
                        Circle()
                            .fill(option.swatchFill)
                            .frame(width: 28, height: 28)
                            .overlay {
                                Circle()
                                    .strokeBorder(
                                        option == .ivory ? Color.black.opacity(0.18) : Color.white.opacity(0.18),
                                        lineWidth: 1
                                    )
                            }
                            .overlay {
                                if colorway == option {
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: 2)
                                        .padding(-4)
                                }
                            }
                            .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                            .contentShape(Circle())
                    }
                    .buttonStyle(SoftEnamelTextButtonStyle())
                    .accessibilityLabel(option.accessibilityLabel)
                    .accessibilityIdentifier(option.accessibilityID)
                    .accessibilityAddTraits(colorway == option ? [.isSelected] : [])
                }
            }

            shareAction
        }
    }

    @ViewBuilder
    private var shareAction: some View {
        if let shareImage {
            ShareLink(
                item: Image(uiImage: shareImage),
                preview: SharePreview("TimeBox collection", image: Image(uiImage: shareImage))
            ) {
                SharePosterCTALabel()
            }
            .buttonStyle(SharePosterCTAButtonStyle())
            .simultaneousGesture(TapGesture().onEnded {
                Haptics.mediumImpact()
                onShare()
            })
            .accessibilityIdentifier("collection-share-action")
            .accessibilityLabel("Share")
        } else {
            Button(action: {}) {
                SharePosterCTALabel()
            }
            .buttonStyle(SharePosterCTAButtonStyle())
            .disabled(true)
            .opacity(AppTheme.SoftEnamel.disabledOpacity)
            .accessibilityIdentifier("collection-share-action")
            .accessibilityLabel("Share")
        }
    }

    private func posterSize(in canvas: CGSize) -> CGSize {
        let maxWidth = max(0, canvas.width - (AppTheme.Layout.collectionSharePosterInset * 2))
        let reservedChrome: CGFloat = 44 + 50 + 44 + 50 + 40
        let maxHeight = max(0, canvas.height - reservedChrome)
        let widthFromHeight = maxHeight * (9.0 / 16.0)
        let width = min(maxWidth, widthFromHeight)
        let height = width * (16.0 / 9.0)
        return CGSize(width: width, height: height)
    }

    private func refreshShareImage() {
        shareImage = CollectionShareRenderer.render(snapshot, colorScheme: colorScheme)
    }
}

/// Kept so Collection can present the rebuilt Story Poster through the old name.
struct CollectionSharePopupContent: View {
    let watches: [Watch]
    let valuations: [WatchValuation]
    var onShare: () -> Void

    var body: some View {
        ShareCollectionView(watches: watches, valuations: valuations, onShare: onShare)
    }
}

private struct ShareHairlineGhostButton: View {
    var icon: String
    var title: String
    var accessibilityID: String
    var accessibilityLabel: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .offset(SoftEnamelGlyph.opticalOffset(for: icon))
                Text(title)
                    .font(AppTheme.Typography.helvetica(size: 14, weight: .semibold, relativeTo: .subheadline))
                    .tracking(AppTheme.Tracking.tight)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
            .background {
                Capsule()
                    .fill(Color.white.opacity(0.04))
            }
            .overlay {
                Capsule()
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            }
        }
        .buttonStyle(SharePosterCTAButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct SharePosterCTALabel: View {
    var body: some View {
        HStack(spacing: AppTheme.Space.xs) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 15, weight: .semibold))
                .offset(SoftEnamelGlyph.opticalOffset(for: "square.and.arrow.up"))
            Text("Share")
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
        }
        .foregroundStyle(Color.black)
        .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.collectionShareCTAHeight)
        .background {
            RoundedRectangle(cornerRadius: AppTheme.Layout.collectionShareCTARadius, style: .continuous)
                .fill(Color.white)
        }
    }
}

private struct SharePosterCTAButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? AppTheme.SoftEnamel.pressedScale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(AppTheme.Motion.press, value: configuration.isPressed)
    }
}

/// Compact editor for Story Poster watch selection and order. Caps at 6 watches.
struct SharePosterEditView: View {
    let watches: [Watch]
    @Binding var selectedIDs: [UUID]

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text("Edit poster")
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityIdentifier("collection-share-edit-title")

            Text("Choose up to 6 watches and set their order.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(orderedWatches) { watch in
                        editRow(watch)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 320)
        }
    }

    private var orderedWatches: [Watch] {
        let selected = selectedIDs.compactMap { id in watches.first(where: { $0.id == id }) }
        let remainder = watches.filter { watch in !selectedIDs.contains(watch.id) }
        return selected + remainder
    }

    private func editRow(_ watch: Watch) -> some View {
        let isSelected = selectedIDs.contains(watch.id)
        return HStack(spacing: AppTheme.Space.sm) {
            Button {
                toggle(watch.id)
            } label: {
                HStack(spacing: AppTheme.Space.sm) {
                    WatchArtworkView(
                        style: watch.artworkStyle,
                        reference: watch.reference,
                        brand: watch.brand,
                        model: watch.model,
                        size: 44,
                        presentation: .plain
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model))
                            .font(AppTheme.Typography.watchRowTitle)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                        if let reference = watch.reference {
                            Text(reference)
                                .font(AppTheme.Typography.watchRowReference)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? AppTheme.Color.accent : AppTheme.Color.textTertiary)
                }
            }
            .buttonStyle(SoftEnamelTextButtonStyle())
            .accessibilityIdentifier("collection-share-edit-\(watch.brand ?? "watch")")

            if isSelected {
                VStack(spacing: 0) {
                    Button {
                        move(watch.id, by: -1)
                    } label: {
                        Image(systemName: "chevron.up")
                            .frame(width: 44, height: 28)
                    }
                    .disabled(selectedIDs.first == watch.id)
                    Button {
                        move(watch.id, by: 1)
                    } label: {
                        Image(systemName: "chevron.down")
                            .frame(width: 44, height: 28)
                    }
                    .disabled(selectedIDs.last == watch.id)
                }
                .foregroundStyle(AppTheme.Color.textPrimary)
                .buttonStyle(SoftEnamelTextButtonStyle())
            }
        }
        .padding(.vertical, AppTheme.Space.xs)
    }

    private func toggle(_ id: UUID) {
        Haptics.selection()
        if let index = selectedIDs.firstIndex(of: id) {
            guard selectedIDs.count > 1 else { return }
            selectedIDs.remove(at: index)
        } else if selectedIDs.count < AppTheme.Layout.collectionShareMaxWatches {
            selectedIDs.append(id)
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let index = selectedIDs.firstIndex(of: id) else { return }
        let destination = index + offset
        guard selectedIDs.indices.contains(destination) else { return }
        Haptics.selection()
        selectedIDs.swapAt(index, destination)
    }
}
