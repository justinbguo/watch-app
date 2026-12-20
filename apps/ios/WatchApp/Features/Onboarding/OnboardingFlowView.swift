import SwiftUI
import PhotosUI

struct OnboardingFlowView: View {
    @EnvironmentObject private var appState: AppState
    @State private var step: OnboardingState.Step = .hook
    @State private var watchCount: String?
    @State private var priceRange: String?
    @State private var makers: Set<String> = []
    @State private var identification: WatchIdentificationResult?
    @State private var photoData: Data?
    @State private var selectedSampleID: String?
    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var purchasePrice = ""
    @State private var estimatedValue = ""
    @State private var buildingIndex = 0
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            if showsProgress {
                ProgressTrack(progress: progress)
                    .padding(.horizontal, Tokens.Space.lg)
                    .padding(.top, Tokens.Space.md)
                    .accessibilityIdentifier("onboarding-progress")
            }

            Group {
                switch step {
                case .hook:
                    HookView(
                        onGetStarted: startQuestions,
                        onExploreDemo: exploreDemo
                    )
                case .watchCount:
                    QuestionView(
                        title: "How many watches do you own?",
                        subtitle: "A rough count is enough. You can add pieces later.",
                        options: OnboardingAnswers.watchCounts,
                        selection: watchCount,
                        onSelect: { watchCount = $0 },
                        onContinue: { advance(to: .priceRange) }
                    )
                case .priceRange:
                    QuestionView(
                        title: "What is your typical price range?",
                        subtitle: "This helps us frame value, not lock you in.",
                        options: OnboardingAnswers.priceRanges.map(\.label),
                        selection: priceRange,
                        onSelect: { priceRange = $0 },
                        onContinue: { advance(to: .makers) }
                    )
                case .makers:
                    MakersQuestionView(
                        selection: $makers,
                        onContinue: {
                            appState.applyAnswers(
                                watchCount: watchCount,
                                priceRange: priceRange,
                                makers: Array(makers).sorted()
                            )
                            advance(to: .addWatch)
                        }
                    )
                case .addWatch:
                    AddFirstWatchView(
                        onSample: { sample in
                            selectedSampleID = sample.id
                            photoData = nil
                            beginIdentification()
                        },
                        onPhoto: { data in
                            selectedSampleID = nil
                            photoData = data
                            beginIdentification()
                        },
                        onManual: beginManual
                    )
                case .building:
                    BuildingCollectionView(stepIndex: buildingIndex)
                case .aha:
                    AhaMomentView(
                        identification: identification,
                        artwork: identification?.artworkStyle ?? .generic,
                        brand: $brand,
                        model: $model,
                        reference: $reference,
                        purchasePrice: $purchasePrice,
                        estimatedValue: $estimatedValue,
                        collectionTotalCents: previewCollectionTotal,
                        errorMessage: errorMessage,
                        onConfirm: confirmWatch
                    )
                case .paywall:
                    PaywallView(placement: .onboardingEnd, onFinished: finishOnboarding)
                case .done:
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .watchScreenBackground()
        .onAppear {
            step = appState.onboarding.currentStep == .done ? .hook : appState.onboarding.currentStep
            appState.recordOnboardingStep(step)
        }
    }

    private var showsProgress: Bool {
        [.watchCount, .priceRange, .makers, .addWatch].contains(step)
    }

    private var progress: Double {
        switch step {
        case .watchCount: return 0.25
        case .priceRange: return 0.50
        case .makers: return 0.75
        case .addWatch: return 1.0
        default: return 0
        }
    }

    private var previewCollectionTotal: Int {
        CurrencyMath.cents(fromDollarString: estimatedValue) ?? identification?.estimatedMarketValueCents ?? 0
    }

    private func startQuestions() {
        advance(to: .watchCount)
    }

    private func exploreDemo() {
        appState.exploreDemoCollection()
    }

    private func advance(to next: OnboardingState.Step) {
        withAnimation(Tokens.Motion.standard) {
            step = next
        }
        appState.recordOnboardingStep(next)
    }

    private func beginManual() {
        identification = PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: nil)
        brand = ""
        model = ""
        reference = ""
        purchasePrice = ""
        estimatedValue = ""
        advance(to: .aha)
    }

    private func beginIdentification() {
        advance(to: .building)
        buildingIndex = 0
        Task {
            await animateBuilding()
            let result = await appState.identify(sampleID: selectedSampleID, photoData: photoData)
            await MainActor.run {
                identification = result
                brand = result.brand
                model = result.model
                reference = result.referenceNumber
                estimatedValue = String(result.estimatedMarketValueCents / 100)
                purchasePrice = ""
                advance(to: .aha)
            }
        }
    }

    private func animateBuilding() async {
        let steps = LaunchConfiguration.isUITestMode ? 2 : 4
        for index in 0..<steps {
            await MainActor.run { buildingIndex = index }
            try? await Task.sleep(nanoseconds: LaunchConfiguration.isUITestMode ? 80_000_000 : 350_000_000)
        }
    }

    private func confirmWatch() {
        errorMessage = nil
        let valueCents = CurrencyMath.cents(fromDollarString: estimatedValue)
            ?? identification?.estimatedMarketValueCents
            ?? 0
        let costCents = CurrencyMath.cents(fromDollarString: purchasePrice)
        let overridden = (identification ?? PlaceholderWatchIdentifier.identify(sampleID: nil, photoData: nil))
            .applyingManualOverride(
                brand: brand.trimmingCharacters(in: .whitespacesAndNewlines),
                model: model.trimmingCharacters(in: .whitespacesAndNewlines),
                referenceNumber: reference.trimmingCharacters(in: .whitespacesAndNewlines),
                estimatedMarketValueCents: valueCents
            )
        let wasEdited = overridden.brand != identification?.brand
            || overridden.model != identification?.model
            || overridden.referenceNumber != identification?.referenceNumber
        var photoPath: String?
        if let photoData {
            photoPath = try? appState.savePhoto(photoData, watchID: UUID())
        }
        let draft = WatchDraft(
            brand: overridden.brand.isEmpty ? "Unknown" : overridden.brand,
            model: overridden.model.isEmpty ? "Watch" : overridden.model,
            reference: overridden.referenceNumber,
            costCents: costCents,
            identificationStatus: wasEdited || identification?.confidence == 0 ? .manual : .identified,
            identificationConfidence: overridden.confidence,
            artworkStyle: overridden.artworkStyle,
            photoPath: photoPath,
            estimatedMarketValueCents: valueCents,
            historicalSeries: overridden.historicalSeries.isEmpty
                ? SampleWatchCatalog.twelveMonthSeries(endingAt: max(valueCents, 1_000), seed: overridden.referenceNumber)
                : overridden.historicalSeries
        )
        do {
            try appState.addWatch(draft)
            appState.track("paywall_viewed", properties: ["placement": PaywallPlacement.onboardingEnd.rawValue])
            advance(to: .paywall)
        } catch {
            errorMessage = "Could not save this watch. Try again."
        }
    }

    private func finishOnboarding() {
        appState.completeOnboarding(path: "first_watch")
    }
}
