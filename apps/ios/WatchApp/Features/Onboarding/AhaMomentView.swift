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
    ) -> Int {
        CurrencyMath.cents(fromDollarString: estimatedValue)
            ?? identification?.estimatedMarketValueCents
            ?? 0
    }
}

struct AhaMomentView: View {
    let identification: WatchIdentificationResult?
    var photoData: Data?
    let artwork: WatchArtworkStyle
    @Binding var brand: String
    @Binding var model: String
    @Binding var reference: String
    @Binding var purchasePrice: String
    @Binding var estimatedValue: String
    @Binding var notes: String
    @Binding var hasBox: Bool?
    @Binding var hasPapers: Bool?
    let collectionTotalCents: Int
    var errorMessage: String?
    var onConfirm: () -> Void

    private var allowsIdentityEditing: Bool {
        ConfirmWatchPresentation.allowsIdentityEditing(identification: identification)
    }

    private var watchValueCents: Int {
        ConfirmWatchPresentation.watchValueCents(
            estimatedValue: estimatedValue,
            identification: identification
        )
    }

    /// The keyboard leaves half the screen, so the watch and the total make room for the field.
    @State private var isKeyboardUp = false

    var body: some View {
        OnboardingStagePage(stageMinimum: isKeyboardUp ? 0 : AppTheme.Layout.onboardingStageWatchMinimum, footerPadding: AppTheme.Space.md) {
            identity
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                if allowsIdentityEditing { identityFields }
                section("What did you pay?") {
                    PriceEntry(
                        text: $purchasePrice,
                        worthCents: watchValueCents > 0 ? watchValueCents : nil,
                        fieldID: "field-cost",
                        gainID: "aha-watch-value"
                    )
                }
                section("What came with it?") {
                    HStack(spacing: AppTheme.Space.sm) {
                        inclusion("Box", $hasBox, id: "field-box")
                        inclusion("Papers", $hasPapers, id: "field-papers")
                    }
                }
                section("Notes") {
                    TrayField(
                        title: "Where it came from, service history, serial",
                        text: $notes,
                        lines: 1...6,
                        accessibilityID: "field-notes"
                    )
                    tags
                }
                if let errorMessage {
                    TrayError(message: errorMessage, accessibilityID: "aha-error")
                }
            }
        } footer: {
            if !isKeyboardUp {
                HStack {
                    Text("Your collection")
                        .font(AppTheme.Typography.feedMeta)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    Spacer()
                    MoneyText(cents: collectionTotalCents, font: AppTheme.Typography.moneyCaption)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("aha-collection-total")
                }
                .padding(.bottom, AppTheme.Space.xs)
            }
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
            withAnimation(AppTheme.Motion.quick) { isKeyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(AppTheme.Motion.quick) { isKeyboardUp = false }
        }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "aha-result")
        }
    }

    // MARK: Stage

    private var identity: some View {
        VStack(spacing: AppTheme.Space.md) {
            if !isKeyboardUp {
                WatchScanHeroArtwork(
                    sample: catalogWatch,
                    photoData: catalogWatch == nil ? photoData : nil,
                    size: AppTheme.Layout.confirmWatchArtwork,
                    style: artwork,
                    brand: brand,
                    model: model,
                    reference: reference
                )
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
                .environment(\.colorScheme, .dark)
            }
            VStack(spacing: AppTheme.Space.xxs) {
                if allowsIdentityEditing {
                    Text(displayName)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("aha-title")
                } else {
                    Text(brand)
                        .font(AppTheme.Typography.callout)
                        .opacity(0.75)
                        .accessibilityIdentifier("field-brand")
                    Text(WatchNameFormatting.displayModel(brand: brand, model: model))
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .accessibilityIdentifier("field-model")
                }
                if !reference.isEmpty {
                    Text(reference)
                        .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                        .tracking(AppTheme.Tracking.numeric)
                        .opacity(0.75)
                        .accessibilityIdentifier("field-reference")
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(AppTheme.WatchStage.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppTheme.Space.xl)
    }

    // MARK: Sheet

    private var identityFields: some View {
        section("Which watch is it?") {
            TrayField(title: "Brand", text: $brand, accessibilityID: "field-brand")
            TrayField(title: "Model", text: $model, accessibilityID: "field-model")
            HStack(spacing: AppTheme.Space.sm) {
                TrayField(title: "Reference", text: $reference, usesMono: true, accessibilityID: "field-reference")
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

    /// One tap adds or removes a common note.
    private var tags: some View {
        let selected = WatchNoteTag.parts(of: notes)
        return WrappingRows(spacing: AppTheme.Space.xs) {
            ForEach(WatchNoteTag.all, id: \.self) { tag in
                TrayChip(
                    title: tag,
                    isSelected: selected.contains(tag),
                    accessibilityID: "note-\(tag)"
                ) { notes = WatchNoteTag.toggling(tag, in: notes) }
            }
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

    /// The catalog render wins over the collector's photo, which is still saved with the watch.
    private var catalogWatch: SampleWatchReference? {
        identification?.catalogID
            .flatMap { WatchCatalog.reference(id: $0) }
            .flatMap { WatchCatalog.bundledArtworkID(for: $0) == nil ? nil : $0 }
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
            if let worthCents {
                note(worthCents)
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

    private func note(_ worth: Int) -> Text {
        let value = Text("Worth \(CurrencyMath.formatUSD(cents: worth)) now")
        guard let costCents, costCents > 0 else { return value + Text(".") }
        let gain = worth - costCents
        return value + Text(", ")
            + Text(CurrencyMath.formatSignedUSD(cents: gain))
                .foregroundStyle(gain < 0 ? AppTheme.Color.negative : AppTheme.Color.positive)
                .fontWeight(.semibold)
            + Text(" since you bought it.")
    }
}
