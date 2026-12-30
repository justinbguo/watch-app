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
    var onConfirm: () -> Void

    private var allowsIdentityEditing: Bool {
        ConfirmWatchPresentation.allowsIdentityEditing(identification: identification)
    }

    private var watchValueCents: Int? {
        ConfirmWatchPresentation.watchValueCents(
            estimatedValue: estimatedValue,
            identification: identification
        )
    }

    @State private var isKeyboardUp = false

    var body: some View {
        OnboardingStagePage(stageMinimum: 0, footerPadding: AppTheme.Space.md) {
            identity
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                // A listed watch had its price on the page before.
                if allowsIdentityEditing {
                    if onReport != nil || hasScanEstimate { scanAnswer }
                    identityFields
                }
                section("What did you pay?") {
                    PriceEntry(
                        text: $purchasePrice,
                        worthCents: watchValueCents.flatMap { $0 > 0 ? $0 : nil },
                        isTypical: identification?.scan?.isTypicalPrice == true,
                        emptyHint: emptyPriceHint,
                        fieldID: "field-cost",
                        gainID: "aha-watch-value"
                    )
                }
                section("Condition") {
                    WrappingRows(spacing: AppTheme.Space.xs) {
                        ForEach(WatchCondition.standard, id: \.self) { option in
                            TrayChip(title: option, isSelected: condition == option, accessibilityID: "condition-\(option.lowercased())") {
                                condition = condition == option ? nil : option
                            }
                        }
                    }
                    WatchNoteTagRow(tags: WatchNoteTag.condition, notes: $notes)
                }
                section("What came with it?") {
                    HStack(spacing: AppTheme.Space.sm) {
                        inclusion("Box", $hasBox, id: "field-box")
                        inclusion("Papers", $hasPapers, id: "field-papers")
                    }
                    WatchNoteTagRow(tags: WatchNoteTag.extras, notes: $notes)
                }
                section("Where did you get it?") {
                    WatchNoteTagRow(tags: WatchNoteTag.origin, notes: $notes)
                    WrappingRows(spacing: AppTheme.Space.xs) {
                        ForEach(WatchNoteTag.marketplaces) { WatchNoteTagChip(tag: $0.name, logo: $0.logo, notes: $notes) }
                    }
                }
                section("What is it to you?") { PersonalTagPicker(notes: $notes) }
                section("Notes") {
                    TrayField(
                        title: "Service history, serial, the story",
                        text: $notes,
                        lines: 1...6,
                        accessibilityID: "field-notes"
                    )
                }
                if let errorMessage {
                    TrayError(message: errorMessage, accessibilityID: "aha-error")
                }
            }
        } footer: {
            PrimaryButton(title: "Save to collection", accessibilityID: "aha-save", action: onConfirm)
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

    // MARK: Stage

    private var identity: some View {
        HStack(spacing: AppTheme.Space.md) {
            WatchArtworkView(
                brand: brand,
                reference: reference,
                slug: identification?.catalogID,
                isOwned: identification?.catalogID == nil,
                picture: picture,
                ownPhoto: photoData,
                size: AppTheme.Layout.confirmWatchArtwork,
                presentation: .plain
            )
            .environment(\.colorScheme, .dark)
            VStack(alignment: .leading, spacing: 2) {
                if allowsIdentityEditing {
                    Text(displayName)
                        .font(AppTheme.Typography.title3)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("aha-title")
                } else {
                    Text(brand)
                        .font(AppTheme.Typography.feedMeta)
                        .opacity(0.75)
                        .accessibilityIdentifier("field-brand")
                    Text(WatchNameFormatting.displayModel(brand: brand, model: model))
                        .font(AppTheme.Typography.title3)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("field-model")
                }
                if !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 13, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                        .opacity(0.75)
                        .accessibilityIdentifier("field-reference")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(AppTheme.WatchStage.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppTheme.Space.lg)
    }

    // MARK: Sheet

    private var identityFields: some View {
        section("Which watch is it?") {
            if identification?.scan != nil {
                Text("We read this name from your photo, so fix anything that looks wrong.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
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
            WatchDetailRow(title: "Estimate", value: estimateText, usesMono: watchValueCents != nil, showsDivider: false, accessibilityID: "aha-estimate")
            // The row pads itself to line up with a full-width page.
            .padding(.horizontal, -AppTheme.Space.md)
            PriceSourceLinks(
                sources: identification?.scan?.sources ?? [],
                pricedOn: identification?.scan?.pricedOn,
                hasOtherColors: identification?.scan?.hasOtherColors == true
            )
            if let onReport, !isPricing {
                TextLinkButton(title: PriceReportCopy.link(hasPrice: watchValueCents != nil), accessibilityID: "price-report-open", action: onReport)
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
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func inclusion(_ title: String, _ value: Binding<Bool?>, id: String) -> some View {
        Toggle(title, isOn: Binding(get: { value.wrappedValue ?? false }, set: {
            Haptics.selection()
            value.wrappedValue = $0
        }))
        .font(AppTheme.Typography.callout)
        .foregroundStyle(AppTheme.Color.textPrimary)
        .tint(AppTheme.Color.accent)
        .padding(.horizontal, AppTheme.Space.md)
        .frame(minHeight: 56)
        .background(AppTheme.Color.canvas, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        .accessibilityIdentifier(id)
    }

    private var displayName: String {
        let name = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "Add it by hand" : name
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
    let fieldID: String
    let gainID: String

    @FocusState private var isFocused: Bool

    private var costCents: Int? { CurrencyMath.cents(fromDollarString: text) }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("$")
                    .foregroundStyle(text.isEmpty ? AppTheme.Color.textTertiary : AppTheme.Color.textPrimary)
                    .accessibilityHidden(true)
                TextField("", text: $text, prompt: Text("0").foregroundStyle(AppTheme.Color.textTertiary))
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .keyboardType(.decimalPad)
                    .focused($isFocused)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel("Purchase price")
                    .accessibilityIdentifier(fieldID)
            }
            .font(AppTheme.Typography.mono(size: 40, weight: .bold))
            .tracking(AppTheme.Tracking.hero)
            if let note {
                note
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(gainID)
            }
        }
        .padding(AppTheme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Color.canvas, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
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
                .foregroundStyle(gain < 0 ? AppTheme.Color.negative : AppTheme.Color.positive)
                .fontWeight(.semibold)
            + Text(" since you bought it.")
    }
}
