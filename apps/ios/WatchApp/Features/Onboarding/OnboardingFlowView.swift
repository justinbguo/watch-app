import SwiftUI
import PhotosUI

struct OnboardingFlowView: View {
    @EnvironmentObject private var appState: AppState
    @State private var step: OnboardingState.Step = .hook
    @State private var answers = OnboardingAnswers.empty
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
            if currentStep.showsProgress {
                ProgressTrack(progress: OnboardingFlow.progress(for: step))
                    .padding(.horizontal, AppTheme.Space.lg)
                    .padding(.top, AppTheme.Space.md)
                    .accessibilityIdentifier("onboarding-progress")
            }

            stepContent
                .id(step)
                .transition(stepTransition)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .watchScreenBackground()
        .safeAreaPadding(.top, 0)
        .animation(AppTheme.Motion.editorial, value: step)
        .onAppear {
            answers = appState.onboarding.answers
            let restored = appState.onboarding.currentStep
            step = restored == .done ? .hook : restored
            appState.recordOnboardingStep(step)
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch currentStep.kind {
        case .hook:
            HookView(
                onGetStarted: startQuestions,
                onExploreDemo: exploreDemo
            )
        case .question:
            if let question = currentStep.question {
                QuestionView(
                    question: question,
                    selected: OnboardingFlow.selectedOptions(for: question, answers: answers),
                    onSelect: { option in
                        answers = OnboardingFlow.applyingSelection(option, question: question, to: answers)
                        appState.applyAnswers(answers)
                    },
                    onContinue: continueFromQuestion
                )
            }
        case .validation:
            if let validationID = currentStep.validationID {
                ValidationSlideView(
                    content: OnboardingValidation.content(for: validationID, answers: answers),
                    onContinue: advanceToNext
                )
            }
        case .personalizing:
            PersonalizingView(
                stages: OnboardingValidation.personalizingStages(for: answers),
                onFinished: advanceToNext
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

    private var currentStep: OnboardingStep {
        OnboardingFlow.step(for: step)
    }

    private var stepTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    private var previewCollectionTotal: Int {
        CurrencyMath.cents(fromDollarString: estimatedValue) ?? identification?.estimatedMarketValueCents ?? 0
    }

    private func startQuestions() {
        advance(to: OnboardingFlow.next(after: .hook) ?? .watchCount)
    }

    private func exploreDemo() {
        appState.exploreDemoCollection()
    }

    private func continueFromQuestion() {
        appState.applyAnswers(answers)
        advanceToNext()
    }

    private func advanceToNext() {
        guard let next = OnboardingFlow.next(after: step) else { return }
        advance(to: next)
    }

    private func advance(to next: OnboardingState.Step) {
        withAnimation(AppTheme.Motion.editorial) {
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
