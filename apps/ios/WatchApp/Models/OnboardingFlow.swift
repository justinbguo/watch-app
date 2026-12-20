import Foundation

enum OnboardingStepKind: String, Hashable {
    case hook
    case question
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
            persisted: .watchCount,
            question: OnboardingQuestion(
                id: .watchCount,
                title: "How many watches do you own?",
                subtitle: "A rough count is enough. You can add the rest later.",
                options: OnboardingAnswers.watchCounts,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        questionStep(
            persisted: .frustrations,
            question: OnboardingQuestion(
                id: .frustrations,
                title: "What frustrates you about watch collecting?",
                subtitle: "Pick every pain point that sounds familiar.",
                options: OnboardingAnswers.frustrationsOptions,
                mode: .multiple,
                optionAccessibilityPrefix: "option"
            )
        ),
        validationStep(persisted: .validationFrustration, id: .frustration),
        questionStep(
            persisted: .buyLocation,
            question: OnboardingQuestion(
                id: .buyLocation,
                title: "Where do you normally buy your watches?",
                subtitle: "Chrono24, a dealer, or a late-night Reddit thread. Pick the place you use most.",
                options: OnboardingAnswers.buyLocations,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        questionStep(
            persisted: .buyFrequency,
            question: OnboardingQuestion(
                id: .buyFrequency,
                title: "How often do you buy a watch?",
                subtitle: "A rough yearly rhythm is enough. You can change this later.",
                options: OnboardingAnswers.buyFrequencies,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        validationStep(persisted: .validationBuying, id: .buying),
        questionStep(
            persisted: .priceRange,
            question: OnboardingQuestion(
                id: .priceRange,
                title: "What is your typical price range?",
                subtitle: "This helps us frame value. It does not lock a budget.",
                options: OnboardingAnswers.priceRanges.map(\.label),
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        questionStep(
            persisted: .makers,
            question: OnboardingQuestion(
                id: .makers,
                title: "What makers are your favorite?",
                subtitle: "Choose every maker you actually wear or hunt.",
                options: OnboardingAnswers.makers,
                mode: .multiple,
                optionAccessibilityPrefix: "maker"
            )
        ),
        questionStep(
            persisted: .yearlyTarget,
            question: OnboardingQuestion(
                id: .yearlyTarget,
                title: "How many watches do you want to collect this year?",
                subtitle: "We will size the collection around this goal.",
                options: OnboardingAnswers.yearlyTargets,
                mode: .single,
                optionAccessibilityPrefix: "option"
            )
        ),
        validationStep(persisted: .validationYearly, id: .yearly),
        OnboardingStep(
            id: "personalizing",
            kind: .personalizing,
            persistedStep: .personalizing,
            showsProgress: true
        ),
        OnboardingStep(id: "addWatch", kind: .addWatch, persistedStep: .addWatch, showsProgress: true),
        OnboardingStep(id: "building", kind: .building, persistedStep: .building, showsProgress: false),
        OnboardingStep(id: "aha", kind: .aha, persistedStep: .aha, showsProgress: false),
        OnboardingStep(id: "paywall", kind: .paywall, persistedStep: .paywall, showsProgress: false),
        OnboardingStep(id: "done", kind: .done, persistedStep: .done, showsProgress: false)
    ]

    static var progressSteps: [OnboardingStep] {
        steps.filter(\.showsProgress)
    }

    static func step(for persisted: OnboardingState.Step) -> OnboardingStep {
        steps.first { $0.persistedStep == persisted } ?? steps[0]
    }

    static func next(after persisted: OnboardingState.Step) -> OnboardingState.Step? {
        guard let index = steps.firstIndex(where: { $0.persistedStep == persisted }) else { return nil }
        let nextIndex = steps.index(after: index)
        guard nextIndex < steps.endIndex else { return nil }
        return steps[nextIndex].persistedStep
    }

    static func progress(for persisted: OnboardingState.Step) -> Double {
        let tracked = progressSteps
        guard let index = tracked.firstIndex(where: { $0.persistedStep == persisted }) else { return 0 }
        return Double(index + 1) / Double(tracked.count)
    }

    static func canContinue(question: OnboardingQuestion, answers: OnboardingAnswers) -> Bool {
        switch question.id {
        case .watchCount:
            return answers.watchCount != nil
        case .frustrations:
            return !answers.frustrations.isEmpty
        case .buyLocation:
            return answers.buyLocation != nil
        case .buyFrequency:
            return answers.buyFrequency != nil
        case .priceRange:
            return answers.priceRange != nil
        case .makers:
            return !answers.favoriteMakers.isEmpty
        case .yearlyTarget:
            return answers.yearlyCollectTarget != nil
        }
    }

    static func selectedOptions(for question: OnboardingQuestion, answers: OnboardingAnswers) -> Set<String> {
        switch question.id {
        case .watchCount:
            return Set([answers.watchCount].compactMap { $0 })
        case .frustrations:
            return Set(answers.frustrations)
        case .buyLocation:
            return Set([answers.buyLocation].compactMap { $0 })
        case .buyFrequency:
            return Set([answers.buyFrequency].compactMap { $0 })
        case .priceRange:
            return Set([answers.priceRange].compactMap { $0 })
        case .makers:
            return Set(answers.favoriteMakers)
        case .yearlyTarget:
            return Set([answers.yearlyCollectTarget].compactMap { $0 })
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
            next.buyLocation = option
        case .buyFrequency:
            next.buyFrequency = option
        case .priceRange:
            next.priceRange = option
        case .makers:
            next.toggleMaker(option)
        case .yearlyTarget:
            next.yearlyCollectTarget = option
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

    private static func validationStep(
        persisted: OnboardingState.Step,
        id: OnboardingValidationID
    ) -> OnboardingStep {
        OnboardingStep(
            id: persisted.rawValue,
            kind: .validation,
            persistedStep: persisted,
            validationID: id,
            showsProgress: true
        )
    }
}
