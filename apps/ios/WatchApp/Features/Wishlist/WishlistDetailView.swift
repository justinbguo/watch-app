import SwiftUI

/// Wishlist detail. `WatchDetailPage` owns the layout; this view adds the target price and notes.
struct WishlistDetailView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let watch: WishlistWatch

    @State private var form: WishlistForm
    @State private var movingItem: WishlistItem?
    @State private var hasMoved = false
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case target, notes
    }

    private struct FieldPlacement: Equatable {
        var field: Field?
        var hasDock: Bool
    }

    init(watch: WishlistWatch, saved: WishlistItem?) {
        self.watch = watch
        _form = State(initialValue: WishlistForm(item: saved, marketValueCents: watch.marketValueCents))
    }

    var body: some View {
        ScrollViewReader { proxy in
            page
                .task(id: FieldPlacement(field: focusedField, hasDock: needsSave)) {
                    guard let focusedField else { return }
                    // The system scrolls before the save dock appears, which leaves the field under it.
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion)) {
                        proxy.scrollTo(focusedField, anchor: .bottom)
                    }
                }
        }
    }

    private var page: some View {
        WatchDetailPage(
            brand: watch.brand,
            model: watch.model,
            reference: watch.reference,
            valueCents: watch.marketValueCents,
            locksMarketPrices: appState.locksMarketPrices,
            onUnlockPrices: { appState.presentPaywall(.priceLock) },
            missingValueText: WatchValueCopy.none,
            hasHistory: !marketHistory.isEmpty,
            points: { range in
                PortfolioAggregator.marketSeries(marketHistory, range: range)
            },
            change: { points in
                WatchDetailChange(
                    cents: PortfolioChartFormatting.deltaCents(in: points, selected: nil),
                    tenthsOfPercent: PortfolioChartFormatting.deltaTenthsOfPercent(in: points, selected: nil)
                )
            }
        ) {
            WatchArtworkView(
                brand: watch.brand,
                reference: watch.reference,
                slug: watch.sample?.id,
                isOwned: false,
                picture: watch.sample?.picture,
                size: AppTheme.Layout.watchDetailHero,
                presentation: .hero
            )
        } actions: {
            WishlistHeartButton(
                isSaved: saved != nil,
                watchName: displayName,
                accessibilityID: "wishlist-detail-heart",
                foreground: AppTheme.Color.textPrimary,
                action: toggleSaved
            )
        } content: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                fields
                    .padding(.horizontal, AppTheme.Space.md)
                specifications
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if needsSave {
                saveDock
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion), value: needsSave)
        .customPopup(
            item: $movingItem,
            style: .tray,
            accessibilityID: "wishlist-move-popup",
            closeAccessibilityID: "wishlist-move-popup-close",
            showsCloseButton: false
        ) { item in
            MoveToCollectionSheet(item: item) {
                hasMoved = true
                dismiss()
            }
        }
        .onAppear {
            appState.track("wishlist_detail_viewed", properties: ["brand": watch.brand])
        }
        .task {
            guard watch.focusesTarget else { return }
            // Focus is dropped while the push is still animating.
            try? await Task.sleep(for: .milliseconds(550))
            guard !Task.isCancelled else { return }
            focusedField = .target
        }
    }

    private var saved: WishlistItem? {
        watch.savedItem(in: appState.wishlist)
    }

    private var needsSave: Bool {
        !hasMoved && (saved.map(form.differs(from:)) ?? true)
    }

    private var displayName: String {
        WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model)
    }

    private var marketHistory: [PricePoint] {
        guard let sample = watch.sample else { return [] }
        if let remote = MarketPricingCache.estimate(catalogID: sample.id, reference: sample.referenceNumber),
           !remote.series.isEmpty {
            return remote.series
        }
        return sample.sampleSeries(endingAt: watch.marketValueCents)
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                LabeledField(
                    title: "Target price",
                    text: $form.targetPrice,
                    keyboard: .decimalPad,
                    accessibilityID: "wishlist-price"
                )
                .focused($focusedField, equals: .target)
                Text(form.targetCaption(marketValueCents: watch.marketValueCents))
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(form.hasValidTarget ? AppTheme.Color.textSecondary : AppTheme.Color.negative)
                    .accessibilityIdentifier("wishlist-target-caption")
            }
            .id(Field.target)

            WatchNotesEditor(text: $form.notes, accessibilityID: "wishlist-notes", minHeight: 88)
                .focused($focusedField, equals: .notes)
                .id(Field.notes)

            if let errorMessage {
                Text(errorMessage)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.negative)
            }

            if saved != nil {
                SecondaryButton(
                    title: "Move to Collection",
                    accessibilityID: "move-to-collection-\(watch.brand)",
                    action: moveToCollection
                )
            }
        }
    }

    @ViewBuilder
    private var specifications: some View {
        if let sample = watch.sample, sample.isBuiltIn {
            VStack(spacing: 0) {
                WatchDetailRow(title: "Case size", value: sample.caseSize)
                WatchDetailRow(title: "Movement", value: sample.movement, showsDivider: false)
            }
        }
    }

    private var saveDock: some View {
        PrimaryButton(
            title: saved == nil ? "Save to Wishlist" : "Save changes",
            accessibilityID: "wishlist-save",
            isEnabled: form.hasValidTarget
        ) {
            if save() {
                focusedField = nil
                Haptics.success()
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .background(AppTheme.Color.surface)
    }

    @discardableResult
    private func save() -> Bool {
        errorMessage = nil
        guard form.hasValidTarget else { return false }
        do {
            if let saved {
                try appState.updateWishlistItem(form.applied(to: saved))
            } else {
                try appState.addWishlistItem(watch.draft(targetCents: form.targetCents, notes: form.notes))
            }
            return true
        } catch {
            errorMessage = "Could not save this watch. Try again."
            return false
        }
    }

    /// Removing keeps the typed target and notes on the page, so a second tap restores them.
    private func toggleSaved() {
        guard let saved else {
            save()
            return
        }
        do {
            try appState.deleteWishlistItem(id: saved.id)
        } catch {
            errorMessage = "Could not remove this watch. Try again."
        }
    }

    /// The move copies the saved target and notes, so pending edits are saved first.
    private func moveToCollection() {
        if needsSave, !save() { return }
        movingItem = saved
    }
}
