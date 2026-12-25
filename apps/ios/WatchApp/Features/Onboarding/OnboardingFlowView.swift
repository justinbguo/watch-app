import SwiftUI

struct OnboardingFlowView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: OnboardingState.Step = .hook
    @State private var answers = OnboardingAnswers.empty
    @State private var movesForward = true
    /// Set while a one-tap choice shows its selected state, so a second tap cannot skip a step.
    @State private var isAdvancing = false
    @State private var startedAt = Date()
    @State private var hasSeenValue = false

    var body: some View {
        VStack(spacing: 0) {
            if OnboardingFlow.showsProgress(step) {
                progressHeader
            }
            stepContent
                .id(step)
                .transition(transition)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { background }
        .onAppear(perform: resume)
    }

    private var isOnStage: Bool { step == .hook || step == .reveal }

    private var background: some View {
        ZStack {
            AppTheme.Color.canvas
            WatchDetailStage()
                .opacity(isOnStage ? 1 : 0)
        }
        .ignoresSafeArea()
    }

    private var progressHeader: some View {
        HStack(spacing: AppTheme.Space.xs) {
            BareHeaderIconButton(
                systemImage: "chevron.left",
                accessibilityID: "onboarding-back",
                accessibilityLabel: "Back",
                action: goBack
            )
            ProgressTrack(progress: OnboardingFlow.progress(for: step, answers: answers))
                .accessibilityIdentifier("onboarding-progress")
        }
        .padding(.leading, AppTheme.Space.xs)
        .padding(.trailing, AppTheme.Space.lg)
        .environment(\.colorScheme, isOnStage ? .dark : systemScheme)
    }

    @Environment(\.colorScheme) private var systemScheme

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .favoriteBrand:
            BrandPickerView(
                intent: answers.watchIntent,
                selected: answers.resolvedFavoriteBrand,
                onSelect: { brand in
                    choose(brand.displayName) { $0.selectFavoriteBrand(brand.displayName) }
                },
                onSwitchIntent: {
                    setIntent(answers.watchIntent == .own ? .want : .own)
                }
            )
        case .pickWatch:
            if let brand = WatchmakerBrand.named(answers.resolvedFavoriteBrand) {
                WatchPickView(
                    brand: brand,
                    intent: answers.watchIntent,
                    selectedID: answers.firstWatchID,
                    onSelect: { sample in
                        choose(sample.id) { $0.selectFirstWatch(sample.id) }
                    },
                    onNotListed: {
                        appState.track("onboarding_watch_not_listed", properties: ["brand": brand.displayName])
                        setIntent(.want)
                    }
                )
            }
        case .reveal:
            if let sample = answers.firstWatch {
                WatchRevealView(sample: sample, intent: answers.watchIntent) {
                    finish(choice: answers.watchIntent.rawValue)
                }
                .onAppear { recordFirstValue(sample) }
            }
        case .purchasePrice:
            if let sample = answers.firstWatch {
                PurchasePriceView(
                    sample: sample,
                    savedCents: answers.firstWatchCostCents,
                    onSave: { cents in
                        update { $0.firstWatchCostCents = cents }
                        Haptics.success()
                        finish(choice: "entered")
                    },
                    onSkip: {
                        update { $0.firstWatchCostCents = nil }
                        finish(choice: "skipped")
                    }
                )
            }
        case .collectorGoal:
            GoalView(selected: answers.goal) { goal in
                choose("\(goal)") { $0.collectorGoal = goal.rawValue }
            }
        case .name:
            NameView(
                savedName: answers.name,
                onSave: { name in
                    update { $0.name = name }
                    appState.setDisplayName(name)
                    finish(choice: "entered")
                },
                onSkip: { finish(choice: "skipped") }
            )
        case .age:
            AgeView(
                selected: answers.ageRange,
                onSelect: { range in
                    choose(range.rawValue) { $0.ageRange = range }
                },
                onSkip: {
                    update { $0.ageRange = nil }
                    finish(choice: "skipped")
                }
            )
        case .plan:
            if let sample = answers.firstWatch {
                PlanView(sample: sample, answers: answers) {
                    answers = appState.saveFirstWatch(from: answers)
                    finish(choice: "see_plans")
                }
            }
        case .paywall:
            PaywallView(placement: .onboardingEnd) {
                appState.completeOnboarding(path: answers.watchIntent == .own ? "first_watch" : "first_wish")
            }
        default:
            HookView(
                isSignedIn: appState.preferences.signedInWithApple,
                onAppleSignIn: { name in
                    appState.signInWithApple(name: name)
                    if let name {
                        update {
                            $0.name = name
                            $0.hasAppleName = true
                        }
                    }
                    Haptics.success()
                    finish(choice: "apple")
                },
                onStart: { finish(choice: appState.preferences.signedInWithApple ? "signed_in" : "no_account") },
                onExploreDemo: appState.exploreDemoCollection
            )
        }
    }

    /// Exits only fade. The incoming step slides from the side it belongs to.
    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(x: movesForward ? 48 : -48).combined(with: .opacity),
            removal: .opacity
        )
    }

    private func resume() {
        answers = appState.onboarding.answers
        step = OnboardingFlow.resumeStep(appState.onboarding.currentStep, answers: answers)
        appState.recordOnboardingStep(step)
    }

    private func update(_ change: (inout OnboardingAnswers) -> Void) {
        change(&answers)
        appState.applyAnswers(answers)
    }

    private func setIntent(_ intent: WatchIntent) {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            update { $0.watchIntent = intent }
        }
    }

    /// Shows the selected state for a moment, then advances.
    private func choose(_ choice: String, change: (inout OnboardingAnswers) -> Void) {
        guard !isAdvancing else { return }
        isAdvancing = true
        update(change)
        let current = step
        Task {
            try? await Task.sleep(for: .milliseconds(140))
            isAdvancing = false
            guard step == current else { return }
            finish(choice: choice)
        }
    }

    private func finish(choice: String) {
        guard let next = OnboardingFlow.next(after: step, answers: answers) else { return }
        appState.track("onboarding_step_completed", properties: ["step": step.rawValue, "choice": choice])
        go(to: next, forward: true)
    }

    private func goBack() {
        guard let previous = OnboardingFlow.previous(before: step, answers: answers) else { return }
        go(to: previous, forward: false)
    }

    private func go(to next: OnboardingState.Step, forward: Bool) {
        movesForward = forward
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            step = next
        }
        appState.recordOnboardingStep(next)
    }

    private func recordFirstValue(_ sample: SampleWatchReference) {
        Haptics.success()
        guard !hasSeenValue else { return }
        hasSeenValue = true
        appState.track("first_value_seen", properties: [
            "catalog_id": sample.id,
            "intent": answers.watchIntent.rawValue,
            "seconds": "\(Int(Date().timeIntervalSince(startedAt)))"
        ])
    }
}
