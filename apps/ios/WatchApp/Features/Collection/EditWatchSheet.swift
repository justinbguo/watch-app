import SwiftUI

struct EditWatchSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss

    let watch: Watch

    @State private var brand: String
    @State private var model: String
    @State private var reference: String
    @State private var cost: String
    @State private var notes: String
    @State private var condition: String
    @State private var hasBox: Bool
    @State private var hasPapers: Bool
    @State private var monthBought: Date
    @State private var errorMessage: String?

    init(watch: Watch) {
        self.watch = watch
        _brand = State(initialValue: watch.brand ?? "")
        _model = State(initialValue: watch.model ?? "")
        _reference = State(initialValue: watch.reference ?? "")
        _cost = State(initialValue: watch.costCents.map(CurrencyMath.fieldText(cents:)) ?? "")
        _notes = State(initialValue: watch.personalNotes ?? "")
        _condition = State(initialValue: watch.condition ?? "")
        _hasBox = State(initialValue: watch.hasBox ?? false)
        _hasPapers = State(initialValue: watch.hasPapers ?? false)
        _monthBought = State(initialValue: watch.monthBought ?? Date())
    }

    var body: some View {
        EditTray(
            title: "Edit Watch",
            saveTitle: "Save",
            titleID: "edit-watch-title",
            closeID: "edit-watch-close",
            saveID: "edit-watch-save",
            onClose: close,
            onSave: save
        ) {
            HStack(spacing: AppTheme.Space.sm) {
                TrayField(title: "Brand", text: $brand, accessibilityID: "edit-brand")
                TrayField(title: "Model", text: $model, accessibilityID: "edit-model")
            }
            HStack(spacing: AppTheme.Space.sm) {
                TrayField(title: "Reference", text: $reference, usesMono: true, accessibilityID: "edit-reference")
                TrayField(title: "Purchase price", text: $cost, keyboard: .decimalPad, usesMono: true, accessibilityID: "edit-cost")
            }
            TrayDateField(title: "Purchase date", date: $monthBought, accessibilityID: "edit-purchase-date")
            TrayChipRow(title: "Condition") {
                ForEach(WatchCondition.options(including: watch.condition), id: \.self) { option in
                    let isSelected = WatchCondition.matches(option, condition)
                    TrayChip(title: option, isSelected: isSelected, accessibilityID: "edit-condition-\(option.lowercased())") {
                        condition = isSelected ? "" : option
                    }
                }
            }
            TrayBoxAndPapers(hasBox: $hasBox, hasPapers: $hasPapers, idPrefix: "edit")
            TrayField(title: "Notes", text: $notes, lines: 2...5, accessibilityID: "edit-notes")
            if let errorMessage {
                TrayError(message: errorMessage, accessibilityID: "edit-watch-error")
            }
        }
    }

    private func save() {
        errorMessage = nil
        var updated = watch
        updated.brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let typedReference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.reference = typedReference.isEmpty ? nil : typedReference
        updated.costCents = CurrencyMath.cents(fromDollarString: cost)
        updated.condition = condition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : condition
        updated.personalNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
        updated.hasBox = hasBox
        updated.hasPapers = hasPapers
        updated.monthBought = monthBought
        updated = Self.reconcilingScanMetadata(updated: updated, original: watch)
        do {
            try appState.updateWatch(updated)
            close()
        } catch {
            errorMessage = "Could not save those changes."
        }
    }

    static func reconcilingScanMetadata(updated: Watch, original: Watch) -> Watch {
        var result = updated
        let nameChanged = result.brand != original.brand || result.model != original.model
        let referenceChanged = result.reference != original.reference
        if nameChanged || (referenceChanged && result.price?.ticket.reference != result.reference) {
            result.price = nil
        }
        if original.picture != nil, nameChanged {
            result.picture = .unavailable
        }
        return result
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
