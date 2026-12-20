import SwiftUI

struct OnboardingFlowView: View {
    @EnvironmentObject private var appState: AppState
    @State private var step: OnboardingState.Step = .hook
    @State private var answers = OnboardingAnswers.empty
    @State private var scanAdvanceLocked = false

    var body: some View {
        VStack(spacing: 0) {
            if currentStep.showsProgress {
                progressHeader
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
            let restored = OnboardingFlow.resolvedStep(appState.onboarding.currentStep)
            step = restored == .done ? .hook : restored
            appState.recordOnboardingStep(step)
        }
    }

    private var progressHeader: some View {
        HStack(spacing: AppTheme.Space.sm) {
            if OnboardingFlow.previous(before: step) != nil {
                Button {
                    Haptics.lightImpact()
                    goBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                }
                .buttonStyle(TactileButtonStyle())
                .accessibilityLabel("Back")
                .accessibilityIdentifier("onboarding-back")
            }

            ProgressTrack(progress: OnboardingFlow.progress(for: step))
                .accessibilityIdentifier("onboarding-progress")
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.md)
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
        case .brandPicker:
            if let question = currentStep.question {
                BrandPickerView(
                    question: question,
                    selected: OnboardingFlow.selectedOptions(for: question, answers: answers),
                    onSelect: { option in
                        answers = OnboardingFlow.applyingSelection(option, question: question, to: answers)
                        appState.applyAnswers(answers)
                    },
                    onContinue: continueFromQuestion
                )
            }
        case .scanTry:
            ScanTryView(sample: demoWatch, onScan: {
                scanAdvanceLocked = false
                advanceToNext()
            })
        case .scanIdentifying:
            ScanIdentifyingView(sample: demoWatch, onFinished: finishIdentifying)
        case .scanResult:
            ScanResultView(sample: demoWatch, onContinue: saveDemoWatchAndContinue)
        case .socialProof:
            SocialProofView(onContinue: advanceToNext)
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
        case .addWatch, .building, .aha:
            Color.clear
                .onAppear { advanceToNext() }
        case .paywall:
            PaywallView(placement: .onboardingEnd, onFinished: finishOnboarding)
        case .done:
            Color.clear
        }
    }

    private var currentStep: OnboardingStep {
        OnboardingFlow.step(for: step)
    }

    private var demoWatch: SampleWatchReference {
        WatchmakerBrand.demoWatch(forFavoriteBrand: answers.resolvedFavoriteBrand)
    }

    private var stepTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    private func startQuestions() {
        advance(to: OnboardingFlow.next(after: .hook) ?? .collectorGoal)
    }

    private func exploreDemo() {
        appState.exploreDemoCollection()
    }

    private func continueFromQuestion() {
        appState.applyAnswers(answers)
        advanceToNext()
    }

    private func goBack() {
        guard let previous = OnboardingFlow.previous(before: step) else { return }
        scanAdvanceLocked = false
        advance(to: previous)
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

    private func finishIdentifying() {
        guard !scanAdvanceLocked else { return }
        scanAdvanceLocked = true
        advanceToNext()
    }

    private func saveDemoWatchAndContinue() {
        let sample = demoWatch
        let identification = sample.identification(confidence: sample.sampleConfidence)
        if appState.watches.isEmpty {
            let draft = WatchDraft(
                brand: identification.brand,
                model: identification.model,
                reference: identification.referenceNumber,
                costCents: nil,
                identificationStatus: .identified,
                identificationConfidence: identification.confidence,
                artworkStyle: identification.artworkStyle,
                photoPath: nil,
                estimatedMarketValueCents: identification.estimatedMarketValueCents,
                historicalSeries: identification.historicalSeries
            )
            try? appState.addWatch(draft)
        }
        appState.track("paywall_viewed", properties: ["placement": PaywallPlacement.onboardingEnd.rawValue])
        advanceToNext()
    }

    private func finishOnboarding() {
        appState.completeOnboarding(path: "first_watch")
    }
}
