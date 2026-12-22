import SwiftUI

struct AddWatchSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var phase: Phase = .pick
    @State private var identification: WatchIdentificationResult?
    @State private var photoData: Data?
    @State private var sampleID: String?
    @State private var query = ""
    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var purchasePrice = ""
    @State private var estimatedValue = ""
    @State private var notes = ""
    @State private var buildingIndex = 0
    @State private var errorMessage: String?

    private enum Phase: Equatable {
        case pick
        case building
        case confirm
    }

    var body: some View {
        Group {
            switch phase {
            case .pick:
                WatchCatalogBrowser(
                    query: $query,
                    searchAccessibilityID: "add-watch-search",
                    cameraAccessibilityID: "add-watch-camera",
                    dismissAccessibilityID: "add-watch-close",
                    customTitle: "Enter manually",
                    customAccessibilityID: "enter-manually",
                    catalogRowPrefix: "add-watch-catalog-",
                    onSelectReference: { sample in
                        sampleID = sample.id
                        photoData = nil
                        identify()
                    },
                    onCustom: {
                        identification = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: nil)
                        brand = ""
                        model = ""
                        reference = ""
                        purchasePrice = ""
                        estimatedValue = ""
                        notes = ""
                        phase = .confirm
                    },
                    onPhoto: { data in
                        sampleID = nil
                        photoData = data
                        identify()
                    },
                    onDismiss: { dismiss() }
                )
            case .building:
                BuildingCollectionView(stepIndex: buildingIndex)
                    .watchScreenBackground()
                    .overlay(alignment: .topTrailing) {
                        CloseIconButton(accessibilityID: "add-watch-close") { dismiss() }
                            .padding(AppTheme.Space.md)
                    }
            case .confirm:
                AhaMomentView(
                    identification: identification,
                    artwork: identification?.artworkStyle ?? .generic,
                    brand: $brand,
                    model: $model,
                    reference: $reference,
                    purchasePrice: $purchasePrice,
                    estimatedValue: $estimatedValue,
                    notes: $notes,
                    collectionTotalCents: appState.collectionValueCents + ConfirmWatchPresentation.watchValueCents(
                        estimatedValue: estimatedValue,
                        identification: identification
                    ),
                    errorMessage: errorMessage,
                    onConfirm: save
                )
                .watchScreenBackground()
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close") { dismiss() }
                        .padding(AppTheme.Space.md)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .animation(AppTheme.Motion.reveal, value: phase)
    }

    private func identify() {
        phase = .building
        buildingIndex = 0
        Task {
            let steps = LaunchConfiguration.isUITestMode ? 2 : 4
            for index in 0..<steps {
                await MainActor.run { buildingIndex = index }
                try? await Task.sleep(nanoseconds: LaunchConfiguration.isUITestMode ? 80_000_000 : 300_000_000)
            }
            let result = await appState.identify(sampleID: sampleID, photoData: photoData)
            await MainActor.run {
                identification = result
                brand = result.brand
                model = result.model
                reference = result.referenceNumber
                estimatedValue = String(result.estimatedMarketValueCents / 100)
                notes = ""
                phase = .confirm
            }
        }
    }

    private func save() {
        errorMessage = nil
        guard appState.canAddWatch else {
            dismiss()
            appState.presentPaywall(.featureGate)
            return
        }
        let valueCents = CurrencyMath.cents(fromDollarString: estimatedValue) ?? identification?.estimatedMarketValueCents ?? 0
        var photoPath: String?
        if let photoData {
            photoPath = try? appState.savePhoto(photoData, watchID: UUID())
        }
        let draft = WatchDraft(
            brand: brand.isEmpty ? "Unknown" : brand,
            model: model.isEmpty ? "Watch" : model,
            reference: reference,
            costCents: CurrencyMath.cents(fromDollarString: purchasePrice),
            identificationStatus: identification?.confidence == 0 ? .manual : .identified,
            identificationConfidence: identification?.confidence,
            artworkStyle: identification?.artworkStyle ?? .generic,
            photoPath: photoPath,
            estimatedMarketValueCents: valueCents,
            historicalSeries: identification?.historicalSeries ?? [],
            personalNotes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        do {
            try appState.addWatch(draft)
            dismiss()
        } catch {
            errorMessage = "This plan is at its watch limit."
            appState.presentPaywall(.featureGate)
        }
    }
}
