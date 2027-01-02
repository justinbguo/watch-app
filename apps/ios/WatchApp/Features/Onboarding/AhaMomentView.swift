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

    /// Drops the scanned picture when the collector renamed the watch, so a late image never overwrites it.
    static func resolvedPicture(
        identification: WatchIdentificationResult?,
        brand: String,
        model: String,
        lookup: (ScanDetails) -> WatchPicture
    ) -> WatchPicture? {
        guard let identification,
              !identification.isRenamed(brand: brand, model: model),
              let scan = identification.scan else {
            return nil
        }
        return lookup(scan)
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
    var onClose: (() -> Void)? = nil
    var onEditIdentity: (() -> Void)? = nil
    var onBack: (() -> Void)? = nil
    var onConfirm: () -> Void

    @State private var isKeyboardUp = false
    @State private var showsStory = false
    @State private var showsManualValue = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme

    private var allowsIdentityEditing: Bool {
        onEditIdentity == nil && ConfirmWatchPresentation.allowsIdentityEditing(identification: identification)
    }

    private var watchValueCents: Int? {
        if onEditIdentity != nil { return ManualWatchEntry.amountCents(estimatedValue) }
        return ConfirmWatchPresentation.watchValueCents(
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
                Text("Make it yours.")
                    .font(AppTheme.Typography.display)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .padding(.trailing, AppTheme.TapTarget.minimum)
                identity
                if onEditIdentity != nil {
                    Text("Everything below is optional.")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }
                // Every scanned watch now has an identification result before this page.
                if allowsIdentityEditing {
                    identityFields
                }
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    Text("What did you pay? · Optional")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                        .accessibilityAddTraits(.isHeader)
                    PriceEntry(
                        text: $purchasePrice,
                        worthCents: watchValueCents.flatMap { $0 > 0 ? $0 : nil },
                        isTypical: identification?.scan?.isTypicalPrice == true,
                        emptyHint: emptyPriceHint,
                        usesScanPageStyle: true,
                        preservesInvalidInput: onEditIdentity != nil,
                        isPersonalValue: onEditIdentity != nil,
                        fieldID: "field-cost",
                        gainID: "aha-watch-value"
                    )
                    if onEditIdentity != nil, let issue = ManualWatchEntry.amountError(purchasePrice, label: "purchase price") {
                        TrayError(message: issue, accessibilityID: "manual-cost-error")
                    }
                }
                section("Condition") {
                    conditionBar
                }
                includedItems
                storyRow
                if onEditIdentity != nil { manualValue }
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
        .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.ScanPage.ground, bottomPadding: AppTheme.Space.lg) {
                VStack(spacing: AppTheme.Space.xs) {
                    if onEditIdentity != nil {
                        Text("2 of 2 · Ownership details")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .accessibilityIdentifier("manual-progress")
                    }
                    PrimaryButton(title: "Save to collection", accessibilityID: "aha-save", isEnabled: manualAmountError == nil, action: onConfirm)
                }
            }
            .environment(\.primaryButtonKind, .emerald)
        }
        .background { ScanPageBackground().ignoresSafeArea() }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                if let onBack {
                    CircularIconButton(systemImage: "chevron.left", accessibilityID: "aha-back", accessibilityLabel: "Back to watch result", action: onBack)
                }
                Spacer()
                if let onClose { CloseIconButton(accessibilityID: "add-watch-close", action: onClose) }
            }
            .padding(.horizontal, AppTheme.Space.md)
        }
        .customPopup(isPresented: $showsStory, style: .tray, accessibilityID: "watch-story-tray") {
            WatchStoryTray(notes: $notes, onClose: { showsStory = false })
                .environment(\.primaryButtonKind, .emerald)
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
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.xs))
            : AnyLayout(HStackLayout(spacing: AppTheme.Space.md))
        return layout {
            if !typeSize.isAccessibilitySize {
                WatchArtworkView(
                    brand: brand,
                    reference: reference,
                    slug: identification?.catalogID,
                    isOwned: identification?.catalogID == nil,
                    picture: picture,
                    ownPhoto: photoData,
                    size: 72,
                    presentation: .plain
                )
            }
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                if allowsIdentityEditing {
                    Text(displayName)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("aha-title")
                } else {
                    Text(WatchNameFormatting.displayTitle(brand: brand, model: model))
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("field-brand")
                }
                if !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.ScanPage.dim)
                        .accessibilityIdentifier(allowsIdentityEditing ? "aha-reference-preview" : "field-reference")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(AppTheme.ScanPage.ink)
            if let onEditIdentity {
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                TextLinkButton(title: "Edit", accessibilityID: "manual-edit-identity", action: onEditIdentity)
                    .accessibilityLabel("Edit watch details")
            } else if !typeSize.isAccessibilitySize {
                Spacer(minLength: AppTheme.TapTarget.minimum)
            }
        }
    }

    // MARK: Controls

    private var conditionBar: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            ForEach(WatchCondition.standard, id: \.self) { option in
                let isSelected = condition == option
                Button {
                    Haptics.selection()
                    condition = isSelected ? nil : option
                } label: {
                    Text(option)
                        .font(AppTheme.Typography.inter(size: 14, weight: isSelected ? .semibold : .medium, relativeTo: .subheadline))
                        .foregroundStyle(isSelected ? .white : AppTheme.Color.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: AppTheme.TapTarget.minimum)
                        .background(isSelected ? AppTheme.Color.buttonFill : AppTheme.HairlineGhost.fill(for: colorScheme), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("condition-\(option.lowercased())")
            }
        }
    }

    private var includedItems: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppTheme.Space.sm))
            : AnyLayout(HStackLayout(spacing: AppTheme.Space.sm))
        return layout {
            inclusionTile("Box", systemImage: "shippingbox", value: $hasBox, id: "field-box")
            inclusionTile("Papers", systemImage: "doc.text", value: $hasPapers, id: "field-papers")
        }
    }

    private func inclusionTile(_ title: String, systemImage: String, value: Binding<Bool?>, id: String) -> some View {
        let isOn = value.wrappedValue ?? false
        return Button {
            Haptics.selection()
            value.wrappedValue = !isOn
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                    Image(systemName: systemImage)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(AppTheme.ScanPage.ink)
                Text(title)
                    .font(AppTheme.Typography.inter(size: 16, weight: .medium, relativeTo: .body))
                    .foregroundStyle(AppTheme.ScanPage.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark" : "plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(isOn ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
            }
            .padding(AppTheme.Space.md)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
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
                Image(systemName: "book.closed").foregroundStyle(AppTheme.Color.textPrimary)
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
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier("aha-story")
    }

    // MARK: Unlisted / Manual

    private var manualAmountError: String? {
        guard onEditIdentity != nil else { return nil }
        return ManualWatchEntry.amountError(purchasePrice, label: "purchase price")
            ?? ManualWatchEntry.amountError(estimatedValue, label: "value")
    }

    @ViewBuilder
    private var manualValue: some View {
        if showsManualValue || !estimatedValue.isEmpty {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text("Your valuation · Optional")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                PriceEntry(text: $estimatedValue, usesScanPageStyle: true, preservesInvalidInput: true,
                           fieldLabel: "Your valuation in USD", fieldID: "field-value", gainID: "manual-value-note")
                if let issue = ManualWatchEntry.amountError(estimatedValue, label: "value") {
                    TrayError(message: issue, accessibilityID: "manual-value-error")
                }
                Text("Your own estimate for this watch as it is today. Leave blank if you’re unsure.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            TextLinkButton(title: "Add your own valuation", accessibilityID: "manual-add-value") { showsManualValue = true }
        }
    }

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

    /// The scan has a price or is getting one, so there is nothing to type.
    private var hasScanEstimate: Bool {
        identification?.scan != nil && (isPricing || identification?.estimatedMarketValueCents != nil)
    }

    private var emptyPriceHint: String? {
        if isPricing { return "Still looking for its price. It will fill in by itself." }
        return watchValueCents == nil ? nil : "Add it to see your gain or loss."
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text(title)
                .font(AppTheme.Typography.sectionTitle)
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

/// A successful addition, with collection value as supporting information when available.
struct WatchSavedView: View {
    let brand: String
    let model: String
    let reference: String
    var slug: String?
    var picture: WatchPicture?
    var photoData: Data?
    let collectionTotalCents: Int?
    var watchCount: Int? = nil
    var namespace: Namespace.ID? = nil
    var anotherTitle = "Scan another"
    var onDone: () -> Void
    var onScanAnother: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    Spacer(minLength: AppTheme.Space.sm)
                    VStack(spacing: AppTheme.Space.sm) {
                        Text("A good addition.")
                            .font(AppTheme.Typography.display)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(WatchNameFormatting.displayTitle(brand: brand, model: model))
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .accessibilityIdentifier("saved-watch-title")
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppTheme.Space.lg)

                    watchBox(maxHeight: min(316, max(180, proxy.size.height * 0.44)))

                    VStack(spacing: AppTheme.Space.xxs) {
                        if let collectionTotalCents {
                            Text("Collection value")
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .padding(.top, AppTheme.Space.sm)
                            Text(CurrencyMath.formatUSD(cents: collectionTotalCents))
                                .font(AppTheme.Typography.collectionTotal)
                                .foregroundStyle(AppTheme.Color.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.4)
                                .accessibilityIdentifier("saved-collection-total")
                            if let watchCount {
                                Text(watchCount == 1 ? "1 watch · Updated just now" : "\(watchCount) watches · Updated just now")
                                    .font(AppTheme.Typography.caption)
                                    .foregroundStyle(AppTheme.Color.textSecondary)
                                    .padding(.top, AppTheme.Space.sm)
                            }
                        } else {
                            Text("Your watch and its details are saved.")
                                .font(AppTheme.Typography.feedMeta)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .accessibilityIdentifier("saved-collection-total")
                        }
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppTheme.Space.lg)

                    Spacer(minLength: AppTheme.Space.sm)
                }
                .padding(.vertical, AppTheme.Space.sm)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.ScanPage.ground, bottomPadding: AppTheme.Space.md) {
                VStack(spacing: AppTheme.Space.sm) {
                    PrimaryButton(title: "See my collection", accessibilityID: "saved-done", action: onDone)
                    SecondaryButton(
                        title: anotherTitle,
                        accessibilityID: "saved-scan-another",
                        action: onScanAnother
                    )
                }
            }
            .environment(\.primaryButtonKind, .emerald)
        }
        .background { ScanPageBackground().ignoresSafeArea() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "watch-saved")
        }
    }

    private func watchBox(maxHeight: CGFloat) -> some View {
        WatchArtworkView(
            brand: brand,
            reference: reference,
            slug: slug,
            isOwned: slug == nil,
            picture: picture,
            ownPhoto: photoData,
            size: maxHeight,
            presentation: .plain
        )
        .shadow(color: .black.opacity(0.14), radius: 14, x: 4, y: 10)
        .modifier(ScanWatchContinuity(namespace: namespace))
        .overlay(alignment: .topTrailing) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(AppTheme.Color.accent)
                .padding(.top, AppTheme.Space.xl)
                .accessibilityHidden(true)
        }
        .frame(height: maxHeight + AppTheme.Space.lg)
    }
}

/// A compact purchase-price field with the gain worked out as the collector types.
struct PriceEntry: View {
    @Binding var text: String
    var worthCents: Int?
    /// The worth comes from similar watches, so the line says "about".
    var isTypical = false
    /// Shown until a price is typed, in place of the worth.
    var emptyHint: String?
    var startsFocused = false
    var usesScanPageStyle = false
    /// Manual entry reports malformed values instead of silently rewriting them.
    var preservesInvalidInput = false
    var isPersonalValue = false
    var fieldLabel = "Purchase price"
    let fieldID: String
    let gainID: String

    @FocusState private var isFocused: Bool

    private var costCents: Int? {
        preservesInvalidInput ? ManualWatchEntry.amountCents(text) : CurrencyMath.cents(fromDollarString: text)
    }
    private var primaryColor: Color { usesScanPageStyle ? AppTheme.ScanPage.ink : AppTheme.Color.textPrimary }
    private var secondaryColor: Color { usesScanPageStyle ? AppTheme.ScanPage.dim : AppTheme.Color.textSecondary }
    private var positiveColor: Color { usesScanPageStyle ? AppTheme.ScanPage.accent : AppTheme.Color.positive }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.xs) {
                Text("$")
                    .foregroundStyle(text.isEmpty ? secondaryColor.opacity(0.6) : primaryColor)
                    .accessibilityHidden(true)
                TextField("", text: $text, prompt: Text("Add amount").foregroundStyle(secondaryColor))
                    .foregroundStyle(primaryColor)
                    .keyboardType(.decimalPad)
                    .focused($isFocused)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel(fieldLabel)
                    .accessibilityIdentifier(fieldID)
            }
            .font(AppTheme.Typography.inter(size: 24, weight: .regular, relativeTo: .title2))
            .tracking(0)
            if let note {
                note
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(secondaryColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(gainID)
            }
        }
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: AppTheme.Radius.hairlineGhost, style: .continuous)
                .fill(AppTheme.Color.inputSurface)
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { if startsFocused { isFocused = true } }
        // Rewriting the text on each keystroke drops fast deletes.
        .onChange(of: isFocused) { _, focused in
            if !focused {
                if preservesInvalidInput {
                    if let cents = ManualWatchEntry.amountCents(text) {
                        text = CurrencyMath.formatUSD(cents: cents).replacingOccurrences(of: "$", with: "")
                    }
                } else { text = CurrencyMath.groupedInput(text) }
            }
        }
    }

    private var note: Text? {
        let cost = costCents.flatMap { $0 > 0 ? $0 : nil }
        if let emptyHint, cost == nil || worthCents == nil { return Text(emptyHint) }
        guard let worthCents else { return nil }
        let value = Text(isPersonalValue ? "Your value: \(CurrencyMath.formatUSD(cents: worthCents))" : "Worth \(isTypical ? "about " : "")\(CurrencyMath.formatUSD(cents: worthCents)) now")
        guard let cost else { return value + Text(".") }
        let gain = worthCents - cost
        return value + Text(", ")
            + Text(CurrencyMath.formatSignedUSD(cents: gain))
                .foregroundStyle(gain < 0 ? AppTheme.Color.negative : positiveColor)
                .fontWeight(.semibold)
            + Text(" since you bought it.")
    }
}
