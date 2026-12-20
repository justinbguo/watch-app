import SwiftUI

struct EditWatchSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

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
        _cost = State(initialValue: watch.costCents.map { String($0 / 100) } ?? "")
        _notes = State(initialValue: watch.personalNotes ?? "")
        _condition = State(initialValue: watch.condition ?? "")
        _hasBox = State(initialValue: watch.hasBox ?? false)
        _hasPapers = State(initialValue: watch.hasPapers ?? false)
        _monthBought = State(initialValue: watch.monthBought ?? Date())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.md) {
                    LabeledField(title: "Brand", text: $brand, accessibilityID: "edit-brand")
                    LabeledField(title: "Model", text: $model, accessibilityID: "edit-model")
                    LabeledField(title: "Reference", text: $reference, accessibilityID: "edit-reference")
                    LabeledField(title: "Purchase price", text: $cost, keyboard: .decimalPad, accessibilityID: "edit-cost")
                    LabeledField(title: "Condition", text: $condition, accessibilityID: "edit-condition")

                    DatePicker("Purchase date", selection: $monthBought, displayedComponents: .date)
                        .font(Tokens.Typography.body)
                        .accessibilityIdentifier("edit-purchase-date")

                    Toggle("Box", isOn: $hasBox)
                        .accessibilityIdentifier("edit-box")
                    Toggle("Papers", isOn: $hasPapers)
                        .accessibilityIdentifier("edit-papers")

                    VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                        Text("Notes")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                        TextEditor(text: $notes)
                            .font(Tokens.Typography.body)
                            .frame(minHeight: 96)
                            .padding(Tokens.Space.xs)
                            .background(Tokens.Color.surfaceSecondary)
                            .overlay(
                                RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                            )
                            .accessibilityIdentifier("edit-notes")
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.negative)
                    }

                    PrimaryButton(title: "Save changes", accessibilityID: "edit-watch-save", action: save)
                }
                .padding(Tokens.Space.md)
            }
            .watchScreenBackground()
            .navigationTitle("Edit Watch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func save() {
        errorMessage = nil
        var updated = watch
        updated.brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.reference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.costCents = CurrencyMath.cents(fromDollarString: cost)
        updated.condition = condition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : condition
        updated.personalNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
        updated.hasBox = hasBox
        updated.hasPapers = hasPapers
        updated.monthBought = monthBought
        do {
            try appState.updateWatch(updated)
            dismiss()
        } catch {
            errorMessage = "Could not save those changes."
        }
    }
}
