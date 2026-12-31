import SwiftUI
import UIKit

enum ConfirmWatchPresentation {
    /// Matched catalog or photo identifications stay read-only. Manual entry
    /// with no catalog match keeps Brand, Model, Reference, and value editable.
    static func allowsIdentityEditing(identification: WatchIdentificationResult?) -> Bool {
        guard let identification else { return true }
        if identification.confidence <= 0 { return true }
        let brand = identification.brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = identification.model.trimmingCharacters(in: .whitespacesAndNewlines)
        return brand.isEmpty || model.isEmpty
    }

    static func watchValueCents(
        estimatedValue: String,
        identification: WatchIdentificationResult?
    ) -> Int? {
        CurrencyMath.cents(fromDollarString: estimatedValue) ?? identification?.estimatedMarketValueCents
    }
}

/// Confirm Watch. The page before it covered the watch and its price, so this one only asks what the owner knows.
struct AhaMomentView: View {
    let identification: WatchIdentificationResult?
    var photoData: Data?
    /// The newest picture for a scan.
    var picture: WatchPicture? = nil
    /// True while a price for this scan is being looked up.
    var isPricing = false
    @Binding var brand: String
    @Binding var model: String
    @Binding var reference: String
    @Binding var purchasePrice: String
    @Binding var estimatedValue: String
    @Binding var notes: String
    @Binding var condition: String?
    @Binding var hasBox: Bool?
    @Binding var hasPapers: Bool?
    var errorMessage: String?
    /// Shows the steps behind the price. `nil` without a scan.
    var onReport: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    var onConfirm: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isKeyboardUp = false
    @State private var showsStory = false

    private var allowsIdentityEditing: Bool {
        ConfirmWatchPresentation.allowsIdentityEditing(identification: identification)
    }

    private var watchValueCents: Int? {
        ConfirmWatchPresentation.watchValueCents(
            estimatedValue: estimatedValue,
            identification: identification
        )
    }

    private var storySummary: String {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Where you got it, tags, notes" : trimmed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                identity
                // A listed watch had its price on the page before.
                if allowsIdentityEditing {
                    if onReport != nil || hasScanEstimate { scanAnswer }
                    identityFields
                }
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    Text("What did you pay?")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                        .accessibilityAddTraits(.isHeader)
                    PriceEntry(
                        text: $purchasePrice,
                        worthCents: watchValueCents.flatMap { $0 > 0 ? $0 : nil },
                        isTypical: identification?.scan?.isTypicalPrice == true,
                        emptyHint: emptyPriceHint,
                        usesScanPageStyle: true,
                        fieldID: "field-cost",
                        gainID: "aha-watch-value"
                    )
                }
                section("Condition") {
                    conditionBar
                }
                section("What came with it?") {
                    HStack(spacing: AppTheme.Space.sm) {
                        inclusionTile("Box", systemImage: "shippingbox", value: $hasBox, id: "field-box")
                        inclusionTile("Papers", systemImage: "doc.text", value: $hasPapers, id: "field-papers")
                    }
                }
                storyRow
                if let errorMessage {
                    TrayError(message: errorMessage, accessibilityID: "aha-error")
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.ScanPage.ground, bottomPadding: AppTheme.Space.lg) {
                PrimaryButton(title: "Save to collection", accessibilityID: "aha-save", action: onConfirm)
            }
        }
        .environment(\.primaryButtonKind, colorScheme == .dark ? .white : .emerald)
        .background { ScanPageBackground().ignoresSafeArea() }
        .overlay(alignment: .topTrailing) {
            if let onClose {
                CloseIconButton(accessibilityID: "add-watch-close", action: onClose)
                    .padding(AppTheme.Space.md)
            }
        }
        .customPopup(isPresented: $showsStory, style: .tray, accessibilityID: "watch-story-tray") {
            WatchStoryTray(notes: $notes, onClose: { showsStory = false })
        }
        .scrollDismissesKeyboard(.immediately)
        // Scrolling alone misses swipes that start on a switch or the save button.
        .simultaneousGesture(
            DragGesture(minimumDistance: 16).onChanged { drag in
                guard isKeyboardUp, abs(drag.translation.height) > abs(drag.translation.width) else { return }
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        )
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardUp = false
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "aha-result")
        }
    }

    // MARK: Identity

    private var identity: some View {
        HStack(spacing: AppTheme.Space.md) {
            WatchArtworkView(
                brand: brand,
                reference: reference,
                slug: identification?.catalogID,
                isOwned: identification?.catalogID == nil,
                picture: picture,
                ownPhoto: photoData,
                size: 112,
                presentation: .plain
            )
            VStack(alignment: .leading, spacing: 2) {
                if allowsIdentityEditing {
                    Text(displayName)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("aha-title")
                } else {
                    Text(brand)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                        .accessibilityIdentifier("field-brand")
                    Text(WatchNameFormatting.displayModel(brand: brand, model: model))
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("field-model")
                }
                if !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                        .accessibilityIdentifier("field-reference")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(AppTheme.ScanPage.ink)
            Spacer(minLength: AppTheme.TapTarget.minimum)
        }
    }

    // MARK: Controls

    private var conditionBar: some View {
        HStack(spacing: 4) {
            ForEach(WatchCondition.standard.reversed(), id: \.self) { option in
                let isSelected = condition == option
                Button {
                    Haptics.selection()
                    condition = isSelected ? nil : option
                } label: {
                    Text(option)
                        .font(AppTheme.Typography.inter(size: 14, weight: isSelected ? .semibold : .medium, relativeTo: .subheadline))
                        .foregroundStyle(isSelected ? AppTheme.ScanPage.invertedInk : AppTheme.ScanPage.dim)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 42)
                        .background(isSelected ? AppTheme.ScanPage.ink : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("condition-\(option.lowercased())")
            }
        }
        .padding(4)
        .background(AppTheme.ScanPage.panel, in: Capsule())
    }

    private func inclusionTile(_ title: String, systemImage: String, value: Binding<Bool?>, id: String) -> some View {
        let isOn = value.wrappedValue ?? false
        return Button {
            Haptics.selection()
            value.wrappedValue = !isOn
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                HStack {
                    Image(systemName: systemImage)
                        .font(.system(size: 20, weight: .regular))
                        .foregroundStyle(AppTheme.ScanPage.ink)
                    Spacer()
                    ZStack {
                        Circle()
                            .strokeBorder(AppTheme.ScanPage.ink.opacity(0.2), lineWidth: 1.5)
                            .opacity(isOn ? 0 : 1)
                        Circle()
                            .fill(AppTheme.ScanPage.accent)
                            .opacity(isOn ? 1 : 0)
                        if isOn {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.ScanPage.accentInk)
                        }
                    }
                    .frame(width: 22, height: 22)
                }
                Text(title)
                    .font(AppTheme.Typography.inter(size: 16, weight: .medium, relativeTo: .body))
                    .foregroundStyle(AppTheme.ScanPage.ink)
            }
            .padding(AppTheme.Space.md)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .background(AppTheme.ScanPage.panel, in: RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var storyRow: some View {
        Button {
            Haptics.lightImpact()
            showsStory = true
        } label: {
            HStack(spacing: AppTheme.Space.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add its story")
                        .font(AppTheme.Typography.inter(size: 16, weight: .medium, relativeTo: .body))
                        .foregroundStyle(AppTheme.ScanPage.ink)
                    Text(storySummary)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.ScanPage.dim)
            }
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("aha-story")
    }

    // MARK: Unlisted / Manual

    private var identityFields: some View {
        section("Which watch is it?") {
            if identification?.scan != nil {
                Text("We read this name from your photo, so fix anything that looks wrong.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.ScanPage.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("aha-unlisted-note")
            }
            TrayField(title: "Brand", text: $brand, accessibilityID: "field-brand")
            TrayField(title: "Model", text: $model, accessibilityID: "field-model")
            HStack(spacing: AppTheme.Space.sm) {
                TrayField(title: "Reference", text: $reference, usesMono: true, accessibilityID: "field-reference")
                if !hasScanEstimate {
                    TrayField(
                        title: "Estimated value",
                        text: $estimatedValue,
                        keyboard: .decimalPad,
                        usesMono: true,
                        accessibilityID: "field-value"
                    )
                }
            }
        }
    }

    /// The price of a watch we do not list. It skips the result page, so it is shown here.
    private var scanAnswer: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack {
                Text("Estimate")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.ScanPage.dim)
                Spacer()
                Text(estimateText)
                    .font(watchValueCents != nil ? AppTheme.Typography.mono(size: 16, weight: .semibold) : AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.ScanPage.ink)
                    .accessibilityIdentifier("aha-estimate")
            }
            PriceSourceLinks(
                sources: identification?.scan?.sources ?? [],
                pricedOn: identification?.scan?.pricedOn,
                hasOtherColors: identification?.scan?.hasOtherColors == true
            )
            if let onReport, !isPricing {
                TextLinkButton(
                    title: PriceReportCopy.link(hasPrice: watchValueCents != nil),
                    tint: AppTheme.ScanPage.accent,
                    accessibilityID: "price-report-open",
                    action: onReport
                )
            }
        }
    }

    /// The scan has a price or is getting one, so there is nothing to type.
    private var hasScanEstimate: Bool {
        identification?.scan != nil && (isPricing || identification?.estimatedMarketValueCents != nil)
    }

    private var emptyPriceHint: String? {
        if isPricing { return "Still looking for its price. It will fill in by itself." }
        return watchValueCents == nil ? nil : "Add it to see your gain or loss."
    }

    private var estimateText: String {
        guard let watchValueCents else { return isPricing ? WatchValueCopy.looking : WatchValueCopy.none }
        guard let low = identification?.scan?.lowCents, let high = identification?.scan?.highCents, high > low else {
            return CurrencyMath.formatUSD(cents: watchValueCents)
        }
        return "\(CurrencyMath.formatUSD(cents: low)) to \(CurrencyMath.formatUSD(cents: high))"
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text(title)
                .font(AppTheme.Typography.inter(size: 18, weight: .semibold, relativeTo: .headline))
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.ScanPage.ink)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private var displayName: String {
        let name = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "Add it by hand" : name
    }
}

/// Optional story details tucked behind one row on Confirm Watch.
private struct WatchStoryTray: View {
    @Binding var notes: String
    var onClose: () -> Void

    var body: some View {
        EditTray(
            title: "Add its story",
            saveTitle: "Done",
            titleID: "story-title",
            closeID: "story-close",
            saveID: "story-done",
            onClose: onClose,
            onSave: onClose
        ) {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                group("Condition notes") {
                    WatchNoteTagRow(tags: WatchNoteTag.condition, notes: $notes)
                }
                group("Extras") {
                    WatchNoteTagRow(tags: WatchNoteTag.extras, notes: $notes)
                }
                group("Where did you get it?") {
                    WatchNoteTagRow(tags: WatchNoteTag.origin, notes: $notes)
                    ScrollView(.horizontal) {
                        HStack(spacing: AppTheme.Space.xs) {
                            ForEach(WatchNoteTag.marketplaces) {
                                WatchNoteTagChip(tag: $0.name, logo: $0.logo, notes: $notes)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollClipDisabled()
                }
                group("What is it to you?") {
                    PersonalTagPicker(notes: $notes)
                }
                group("Notes") {
                    TrayField(
                        title: "Service history, serial, the story",
                        text: $notes,
                        lines: 1...6,
                        accessibilityID: "field-notes"
                    )
                }
            }
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text(title)
                .font(AppTheme.Typography.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
            content()
        }
    }
}

/// The payoff after saving: the watch sits in its box under the updated collection total.
struct WatchSavedView: View {
    let brand: String
    let model: String
    let reference: String
    var slug: String?
    var picture: WatchPicture?
    var photoData: Data?
    let collectionTotalCents: Int
    let watchValueCents: Int?
    let watchLowCents: Int?
    let watchHighCents: Int?
    let purchasePriceCents: Int?
    var onDone: () -> Void
    var onScanAnother: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var gainCents: Int? {
        guard let worth = watchValueCents, let cost = purchasePriceCents, worth > 0, cost > 0 else { return nil }
        return worth - cost
    }

    private var rangeText: String? {
        if let low = watchLowCents, let high = watchHighCents, high > low {
            return "\(CurrencyMath.formatUSD(cents: low)) to \(CurrencyMath.formatUSD(cents: high))"
        }
        return watchValueCents.flatMap { $0 > 0 ? CurrencyMath.formatUSD(cents: $0) : nil }
    }

    private var shortName: String {
        let trimmed = WatchNameFormatting.displayModel(brand: brand, model: model)
        return trimmed.isEmpty ? "Your watch" : trimmed
    }

    var body: some View {
        VStack(spacing: AppTheme.Space.lg) {
            Spacer(minLength: AppTheme.Space.md)
            VStack(spacing: AppTheme.Space.xxs) {
                Text("Your collection is worth about")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.ScanPage.dim)
                Text(CurrencyMath.formatUSD(cents: collectionTotalCents))
                    .font(AppTheme.Typography.mono(size: 50, weight: .bold))
                    .tracking(AppTheme.Tracking.hero)
                    .foregroundStyle(AppTheme.ScanPage.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier("saved-collection-total")
                if let gainCents {
                    (Text(CurrencyMath.formatUSD(cents: abs(gainCents)))
                        .foregroundStyle(gainCents < 0 ? AppTheme.Color.negative : AppTheme.ScanPage.accent)
                        .fontWeight(.semibold)
                    + Text(gainCents < 0 ? " less than you paid" : " more than you paid"))
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, AppTheme.Space.lg)

            watchBox

            VStack(spacing: AppTheme.Space.xxs) {
                Text("\(shortName) is in the box")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.ScanPage.ink)
                    .accessibilityIdentifier("saved-watch-title")
                if let rangeText {
                    Text(rangeText)
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, AppTheme.Space.lg)

            Spacer(minLength: AppTheme.Space.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.ScanPage.ground, bottomPadding: AppTheme.Space.md) {
                PrimaryButton(title: "See my collection", accessibilityID: "saved-done", action: onDone)
                TextLinkButton(
                    title: "Scan another",
                    tint: AppTheme.ScanPage.ink,
                    accessibilityID: "saved-scan-another",
                    action: onScanAnother
                )
            }
        }
        .environment(\.primaryButtonKind, colorScheme == .dark ? .white : .emerald)
        .background { ScanPageBackground().ignoresSafeArea() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "watch-saved")
        }
    }

    private var watchBox: some View {
        Color.clear
            .frame(height: 340)
            .overlay {
                HStack(spacing: AppTheme.Space.md) {
                    sideSlot(showsPlus: false)
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [AppTheme.ScanPage.slotTop, AppTheme.ScanPage.slotBottom],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 210, height: 340)
                        WatchArtworkView(
                            brand: brand,
                            reference: reference,
                            slug: slug,
                            isOwned: slug == nil,
                            picture: picture,
                            ownPhoto: photoData,
                            size: 316,
                            presentation: .plain
                        )
                        .shadow(color: .black.opacity(0.32), radius: 14, y: 10)
                    }
                    sideSlot(showsPlus: true)
                }
            }
            .clipped()
    }

    private func sideSlot(showsPlus: Bool) -> some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [AppTheme.ScanPage.slotTop, AppTheme.ScanPage.slotBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 96, height: 280)
            .overlay {
                if showsPlus {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(AppTheme.ScanPage.dim)
                }
            }
    }
}

/// A large dollar amount with the gain worked out as the collector types.
struct PriceEntry: View {
    @Binding var text: String
    var worthCents: Int?
    /// The worth comes from similar watches, so the line says "about".
    var isTypical = false
    /// Shown until a price is typed, in place of the worth.
    var emptyHint: String?
    var startsFocused = false
    var usesScanPageStyle = false
    let fieldID: String
    let gainID: String

    @FocusState private var isFocused: Bool

    private var costCents: Int? { CurrencyMath.cents(fromDollarString: text) }
    private var primaryColor: Color { usesScanPageStyle ? AppTheme.ScanPage.ink : AppTheme.Color.textPrimary }
    private var secondaryColor: Color { usesScanPageStyle ? AppTheme.ScanPage.dim : AppTheme.Color.textSecondary }
    private var positiveColor: Color { usesScanPageStyle ? AppTheme.ScanPage.accent : AppTheme.Color.positive }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("$")
                    .foregroundStyle(text.isEmpty ? secondaryColor.opacity(0.6) : primaryColor)
                    .accessibilityHidden(true)
                TextField("", text: $text, prompt: Text("0").foregroundStyle(secondaryColor.opacity(0.6)))
                    .foregroundStyle(primaryColor)
                    .keyboardType(.decimalPad)
                    .focused($isFocused)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel("Purchase price")
                    .accessibilityIdentifier(fieldID)
            }
            .font(AppTheme.Typography.mono(size: usesScanPageStyle ? 52 : 40, weight: .bold))
            .tracking(AppTheme.Tracking.hero)
            if let note {
                note
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(secondaryColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(gainID)
            }
        }
        .padding(usesScanPageStyle ? 0 : AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if !usesScanPageStyle {
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .fill(AppTheme.Color.canvas)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { if startsFocused { isFocused = true } }
        // Rewriting the text on each keystroke drops fast deletes.
        .onChange(of: isFocused) { _, focused in
            if !focused { text = CurrencyMath.groupedInput(text) }
        }
    }

    private var note: Text? {
        let cost = costCents.flatMap { $0 > 0 ? $0 : nil }
        if let emptyHint, cost == nil || worthCents == nil { return Text(emptyHint) }
        guard let worthCents else { return nil }
        let value = Text("Worth \(isTypical ? "about " : "")\(CurrencyMath.formatUSD(cents: worthCents)) now")
        guard let cost else { return value + Text(".") }
        let gain = worthCents - cost
        return value + Text(", ")
            + Text(CurrencyMath.formatSignedUSD(cents: gain))
                .foregroundStyle(gain < 0 ? AppTheme.Color.negative : positiveColor)
                .fontWeight(.semibold)
            + Text(" since you bought it.")
    }
}
