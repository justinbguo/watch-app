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
    @State private var scannedSample = SampleScanView.samples[0]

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

    private var isOnStage: Bool {
        [.hook, .scanTry, .reveal, .collectionWorth, .priceAlerts, .community, .personalizing].contains(step)
    }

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
            ProgressTrack(progress: OnboardingFlow.progress(for: step))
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
        case .scanTry:
            SampleScanView(
                selected: scannedSample,
                onSelect: { scannedSample = $0 },
                onScanned: { finish(choice: scannedSample.id) }
            )
        case .scanResult:
            WatchScanResultView(
                result: WatchScanCatalog.result(from: scannedSample),
                continueTitle: OnboardingCopy.scanResultAction,
                isSample: true
            ) {
                finish(choice: "continue")
            }
            .onAppear { recordFirstValue(scannedSample, source: "sample_scan") }
        case .collectionYears:
            ChoiceQuestionView(
                title: OnboardingCopy.yearsTitle,
                titleID: "years-title",
                options: CollectingYears.allCases.map { OnboardingOption(id: "\($0)", title: $0.rawValue) },
                selectedID: answers.collectionYears.flatMap(CollectingYears.init(rawValue:)).map { "\($0)" },
                idPrefix: "years"
            ) { id in
                choose(id) { $0.collectionYears = CollectingYears.allCases.first { "\($0)" == id }?.rawValue }
            }
        case .watchCount:
            CollectionSizeView(savedCount: CollectionSize.count(from: answers.watchCount)) { count in
                update {
                    $0.watchCount = CollectionSize.answer(count)
                    $0.watchIntent = count == 0 ? .want : .own
                }
                finish(choice: CollectionSize.answer(count))
            }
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
                .onAppear { recordFirstValue(sample, source: answers.watchIntent.rawValue) }
            }
        case .collectionWorth:
            CollectionWorthView(firstWatch: answers.firstWatch) { finish(choice: "continue") }
        case .priceAlerts:
            PriceAlertsView { finish(choice: "continue") }
        case .priceCheckFrequency:
            ChoiceQuestionView(
                title: OnboardingCopy.frequencyTitle,
                titleID: "frequency-title",
                options: PriceCheckFrequency.allCases.map { OnboardingOption(id: "\($0)", title: $0.rawValue) },
                selectedID: answers.priceCheckFrequency.flatMap(PriceCheckFrequency.init(rawValue:)).map { "\($0)" },
                idPrefix: "frequency"
            ) { id in
                choose(id) { $0.priceCheckFrequency = PriceCheckFrequency.allCases.first { "\($0)" == id }?.rawValue }
            }
        case .trackedPrices:
            TrackedPricesView(savedCount: answers.trackedPriceCount) { count in
                update { $0.trackedPriceCount = count }
                finish(choice: TrackedPrices.label(count))
            }
        case .community:
            CommunityView { finish(choice: "continue") }
        case .name:
            NameView(
                savedName: answers.name,
                savedUsername: claimedHandle.map { String($0.dropFirst()) },
                asksForName: !answers.hasAppleName,
                isAvailable: appState.isHandleAvailable,
                onSave: { name, username in
                    update { $0.name = name }
                    appState.updateProfile(displayName: name, handle: username, bio: appState.profile.bio)
                    Haptics.success()
                    finish(choice: "entered")
                },
                onSkip: { finish(choice: "skipped") }
            )
        case .age:
            ChoiceQuestionView(
                title: OnboardingCopy.ageTitle,
                subtitle: OnboardingCopy.ageSubtitle,
                titleID: "age-title",
                options: AgeRange.allCases.map { OnboardingOption(id: $0.rawValue, title: $0.title) },
                selectedID: answers.ageRange?.rawValue,
                idPrefix: "age",
                skipTitle: OnboardingCopy.ageSkip,
                onSelect: { id in choose(id) { $0.ageRange = AgeRange(rawValue: id) } },
                onSkip: {
                    update { $0.ageRange = nil }
                    finish(choice: "skipped")
                }
            )
        case .collectorGoal:
            ChoiceQuestionView(
                title: OnboardingCopy.goalTitle,
                subtitle: OnboardingCopy.goalSubtitle,
                titleID: "goal-title",
                options: CollectorGoal.allCases.map {
                    OnboardingOption(id: "\($0)", title: $0.rawValue, iconName: $0.iconName)
                },
                selectedID: answers.goal.map { "\($0)" },
                idPrefix: "goal"
            ) { id in
                choose(id) { $0.collectorGoal = CollectorGoal.allCases.first { "\($0)" == id }?.rawValue }
            }
        case .personalizing:
            PersonalizingView(
                watch: answers.firstWatch,
                items: OnboardingCopy.personalizingItems(answers: answers, handle: claimedHandle),
                readyTitle: OnboardingCopy.readyTitle(name: answers.name),
                onStart: { answers = appState.saveFirstWatch(from: answers) },
                onFinished: { finish(choice: "ready") }
            )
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

    /// `nil` while the profile still has the default handle.
    private var claimedHandle: String? {
        let handle = appState.profile.resolvedHandle
        return handle == Profile.defaultHandle ? nil : handle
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
        guard let next = OnboardingFlow.next(after: step) else { return }
        appState.track("onboarding_step_completed", properties: ["step": step.rawValue, "choice": choice])
        go(to: next, forward: true)
    }

    private func goBack() {
        guard let previous = OnboardingFlow.previous(before: step) else { return }
        go(to: previous, forward: false)
    }

    private func go(to next: OnboardingState.Step, forward: Bool) {
        movesForward = forward
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
            step = next
        }
        appState.recordOnboardingStep(next)
    }

    private func recordFirstValue(_ sample: SampleWatchReference, source: String) {
        Haptics.success()
        guard !hasSeenValue else { return }
        hasSeenValue = true
        appState.track("first_value_seen", properties: [
            "catalog_id": sample.id,
            "intent": source,
            "seconds": "\(Int(Date().timeIntervalSince(startedAt)))"
        ])
    }
}
