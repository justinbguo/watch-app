import SwiftUI

/// One field for what the collector paid, with the gain worked out as they type.
struct CostBasisTray: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    let watch: Watch

    @State private var cost: String
    @State private var errorMessage: String?

    init(watch: Watch) {
        self.watch = watch
        _cost = State(initialValue: watch.costCents.map { CurrencyMath.groupedInput(CurrencyMath.fieldText(cents: $0)) } ?? "")
    }

    private var isBlank: Bool { cost.trimmingCharacters(in: .whitespaces).isEmpty }
    private var costCents: Int? { CurrencyMath.cents(fromDollarString: cost) }

    var body: some View {
        EditTray(
            title: "What did you pay?",
            saveTitle: "Save",
            titleID: "cost-title",
            closeID: "cost-close",
            saveID: "cost-save",
            onClose: close,
            onSave: save
        ) {
            PriceEntry(
                text: $cost,
                worthCents: appState.latestValuation(for: watch.id)?.estimatedValueCents,
                startsFocused: true,
                fieldID: "cost-field",
                gainID: "cost-gain"
            )
            if let errorMessage {
                TrayError(message: errorMessage, accessibilityID: "cost-error")
            }
        }
    }

    /// An empty field clears the cost.
    private func save() {
        guard isBlank || costCents != nil else {
            errorMessage = "Enter the price in dollars."
            return
        }
        var updated = appState.watches.first { $0.id == watch.id } ?? watch
        updated.costCents = costCents
        do {
            try appState.updateWatch(updated)
            Haptics.success()
            close()
        } catch {
            errorMessage = "Could not save the price."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
