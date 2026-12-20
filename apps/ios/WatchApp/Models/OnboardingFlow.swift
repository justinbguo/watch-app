import Foundation

enum OnboardingStepKind: String, Hashable {
    case hook
    case question
    case brandPicker
    case scanTry
    case scanIdentifying
    case scanResult
    case socialProof
    case validation
    case personalizing
    case addWatch
    case building
    case aha
    case paywall
    case done
}

enum OnboardingQuestionID: String, Hashable {
    case watchCount
    case frustrations
    case buyLocation
    case buyFrequency
    case priceRange
    case makers
    case yearlyTarget
    case collectorGoal
    case favoriteBrand
    case collectionYears
    case priceCheckFrequency
}

enum OnboardingSelectionMode: String, Hashable {
    case single
    case multiple
}

enum OnboardingValidationID: String, Hashable {
    case frustration
    case buying
    case yearly
}

struct OnboardingQuestion: Hashable {
    var id: OnboardingQuestionID
    var title: String
    var subtitle: String
    var options: [String]
    var mode: OnboardingSelectionMode
    var optionAccessibilityPrefix: String
}

struct OnboardingStep: Identifiable, Hashable {
    var id: String
    var kind: OnboardingStepKind
    var persistedStep: OnboardingState.Step
    var question: OnboardingQuestion? = nil
    var validationID: OnboardingValidationID? = nil
    var showsProgress: Bool
}

/// Declarative onboarding sequence. Reorder, insert, or swap steps here
/// without rewriting `OnboardingFlowView`.
enum OnboardingFlow {
    static let steps: [OnboardingStep] = [
        OnboardingStep(id: "hook", kind: .hook, persistedStep: .hook, showsProgress: false),
        questionStep(
            persisted: .collectorGoal,
            question: OnboardingQuestion(
                id: .collectorGoal,
                title: "What brings you to Watch App?",
                subtitle: "Pick the goal that matters most right now.",
                options: OnboardingAnswers.collectorGoals,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        OnboardingStep(
            id: "favoriteBrand",
            kind: .brandPicker,
            persistedStep: .favoriteBrand,
            question: OnboardingQuestion(
                id: .favoriteBrand,
                title: "Choose your favorite brand",
                subtitle: "We will use this maker for your first scan.",
                options: OnboardingAnswers.makers,
                mode: .single,
                optionAccessibilityPrefix: "brand"
            ),
            showsProgress: true
        ),
        questionStep(
            persisted: .collectionYears,
            question: OnboardingQuestion(
                id: .collectionYears,
                title: "How long have you collected?",
                subtitle: "A rough span is enough. You can change this later.",
                options: OnboardingAnswers.collectionYearOptions,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        questionStep(
            persisted: .priceCheckFrequency,
            question: OnboardingQuestion(
                id: .priceCheckFrequency,
                title: "How often do you check prices?",
                subtitle: "This sets how closely we keep market value in view.",
                options: OnboardingAnswers.priceCheckFrequencies,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        questionStep(
            persisted: .buyLocation,
            question: OnboardingQuestion(
                id: .buyLocation,
                title: "Where do you normally buy your watches?",
                subtitle: "Pick every place you actually use.",
                options: OnboardingAnswers.buyLocationsCatalog,
                mode: .multiple,
                optionAccessibilityPrefix: "option"
            )
        ),
        OnboardingStep(id: "scanTry", kind: .scanTry, persistedStep: .scanTry, showsProgress: true),
        OnboardingStep(id: "scanIdentifying", kind: .scanIdentifying, persistedStep: .scanIdentifying, showsProgress: true),
        OnboardingStep(id: "scanResult", kind: .scanResult, persistedStep: .scanResult, showsProgress: true),
        OnboardingStep(id: "socialProof", kind: .socialProof, persistedStep: .socialProof, showsProgress: true),
        OnboardingStep(
            id: "personalizing",
            kind: .personalizing,
            persistedStep: .personalizing,
            showsProgress: true
        ),
        OnboardingStep(id: "paywall", kind: .paywall, persistedStep: .paywall, showsProgress: false),
        OnboardingStep(id: "done", kind: .done, persistedStep: .done, showsProgress: false)
    ]

    static var progressSteps: [OnboardingStep] {
        steps.filter(\.showsProgress)
    }

    static func resolvedStep(_ persisted: OnboardingState.Step) -> OnboardingState.Step {
        if steps.contains(where: { $0.persistedStep == persisted }) {
            return persisted
        }
        return .hook
    }

    static func step(for persisted: OnboardingState.Step) -> OnboardingStep {
        let resolved = resolvedStep(persisted)
        return steps.first { $0.persistedStep == resolved } ?? steps[0]
    }

    static func next(after persisted: OnboardingState.Step) -> OnboardingState.Step? {
        let resolved = resolvedStep(persisted)
        guard let index = steps.firstIndex(where: { $0.persistedStep == resolved }) else { return nil }
        let nextIndex = steps.index(after: index)
        guard nextIndex < steps.endIndex else { return nil }
        return steps[nextIndex].persistedStep
    }

    static func previous(before persisted: OnboardingState.Step) -> OnboardingState.Step? {
        let resolved = resolvedStep(persisted)
        guard let index = steps.firstIndex(where: { $0.persistedStep == resolved }), index > 0 else {
            return nil
        }
        return steps[steps.index(before: index)].persistedStep
    }

    static func progress(for persisted: OnboardingState.Step) -> Double {
        let tracked = progressSteps
        let resolved = resolvedStep(persisted)
        guard let index = tracked.firstIndex(where: { $0.persistedStep == resolved }) else { return 0 }
        return Double(index + 1) / Double(tracked.count)
    }

    static func canContinue(question: OnboardingQuestion, answers: OnboardingAnswers) -> Bool {
        switch question.id {
        case .watchCount:
            return answers.watchCount != nil
        case .frustrations:
            return !answers.frustrations.isEmpty
        case .buyLocation:
            return !answers.resolvedBuyLocations.isEmpty
        case .buyFrequency:
            return answers.buyFrequency != nil
        case .priceRange:
            return answers.priceRange != nil
        case .makers:
            return !answers.favoriteMakers.isEmpty
        case .yearlyTarget:
            return answers.yearlyCollectTarget != nil
        case .collectorGoal:
            return answers.collectorGoal != nil
        case .favoriteBrand:
            return answers.resolvedFavoriteBrand != nil
        case .collectionYears:
            return answers.collectionYears != nil
        case .priceCheckFrequency:
            return answers.priceCheckFrequency != nil
        }
    }

    static func selectedOptions(for question: OnboardingQuestion, answers: OnboardingAnswers) -> Set<String> {
        switch question.id {
        case .watchCount:
            return Set([answers.watchCount].compactMap { $0 })
        case .frustrations:
            return Set(answers.frustrations)
        case .buyLocation:
            return Set(answers.resolvedBuyLocations)
        case .buyFrequency:
            return Set([answers.buyFrequency].compactMap { $0 })
        case .priceRange:
            return Set([answers.priceRange].compactMap { $0 })
        case .makers:
            return Set(answers.favoriteMakers)
        case .yearlyTarget:
            return Set([answers.yearlyCollectTarget].compactMap { $0 })
        case .collectorGoal:
            return Set([answers.collectorGoal].compactMap { $0 })
        case .favoriteBrand:
            return Set([answers.resolvedFavoriteBrand].compactMap { $0 })
        case .collectionYears:
            return Set([answers.collectionYears].compactMap { $0 })
        case .priceCheckFrequency:
            return Set([answers.priceCheckFrequency].compactMap { $0 })
        }
    }

    static func applyingSelection(
        _ option: String,
        question: OnboardingQuestion,
        to answers: OnboardingAnswers
    ) -> OnboardingAnswers {
        var next = answers
        switch question.id {
        case .watchCount:
            next.watchCount = option
        case .frustrations:
            next.toggleFrustration(option)
        case .buyLocation:
            next.toggleBuyLocation(option)
        case .buyFrequency:
            next.buyFrequency = option
        case .priceRange:
            next.priceRange = option
        case .makers:
            next.toggleMaker(option)
        case .yearlyTarget:
            next.yearlyCollectTarget = option
        case .collectorGoal:
            next.collectorGoal = option
        case .favoriteBrand:
            next.selectFavoriteBrand(option)
        case .collectionYears:
            next.collectionYears = option
        case .priceCheckFrequency:
            next.priceCheckFrequency = option
        }
        return next
    }

    private static func questionStep(
        persisted: OnboardingState.Step,
        question: OnboardingQuestion
    ) -> OnboardingStep {
        OnboardingStep(
            id: persisted.rawValue,
            kind: .question,
            persistedStep: persisted,
            question: question,
            showsProgress: true
        )
    }
}
