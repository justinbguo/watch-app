import Foundation

/// Order of the onboarding screens. Price and goal only apply to a watch the collector owns:
/// wanting a watch already answers the goal question.
enum OnboardingFlow {
    static func steps(for answers: OnboardingAnswers) -> [OnboardingState.Step] {
        var steps: [OnboardingState.Step] = [.hook, .favoriteBrand, .pickWatch, .reveal]
        if answers.watchIntent == .own {
            steps += [.purchasePrice, .collectorGoal]
        }
        return steps + [.plan, .paywall, .done]
    }

    static func next(after step: OnboardingState.Step, answers: OnboardingAnswers) -> OnboardingState.Step? {
        let steps = steps(for: answers)
        guard let index = steps.firstIndex(of: step), index + 1 < steps.count else { return nil }
        return steps[index + 1]
    }

    /// The watch is saved when the plan closes, so the paywall has no way back.
    static func previous(before step: OnboardingState.Step, answers: OnboardingAnswers) -> OnboardingState.Step? {
        let steps = steps(for: answers)
        guard step != .paywall, step != .done,
              let index = steps.firstIndex(of: step), index > 0 else { return nil }
        return steps[index - 1]
    }

    static func showsProgress(_ step: OnboardingState.Step) -> Bool {
        ![.hook, .paywall, .done].contains(step)
    }

    static func progress(for step: OnboardingState.Step, answers: OnboardingAnswers) -> Double {
        let tracked = steps(for: answers).filter(showsProgress)
        guard let index = tracked.firstIndex(of: step) else { return 0 }
        return Double(index + 1) / Double(tracked.count)
    }

    /// Where a relaunch resumes. Steps from older versions, and steps whose watch is missing,
    /// go back to a screen that can still be answered.
    static func resumeStep(_ saved: OnboardingState.Step, answers: OnboardingAnswers) -> OnboardingState.Step {
        let steps = steps(for: answers)
        guard saved != .done, let index = steps.firstIndex(of: saved) else { return .hook }
        if index > 1, answers.resolvedFavoriteBrand == nil { return .favoriteBrand }
        if index > 2, answers.firstWatch == nil { return .pickWatch }
        return saved
    }
}

enum WatchIntent: String, Codable, Hashable {
    case own
    case want
}

/// Raw values are stored in onboarding answers. Changing one drops the saved answer.
enum CollectorGoal: String, CaseIterable, Identifiable {
    case trackValue = "Track what my collection is worth"
    case fairPrice = "Know if a price is fair"
    case nextGrail = "Find the next grail"
    case boxAndPapers = "Keep box and papers organized"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .trackValue: return StyleAIconName.collectionWatch
        case .fairPrice: return StyleAIconName.priceChart
        case .nextGrail: return StyleAIconName.grailTrophy
        case .boxAndPapers: return StyleAIconName.boxPapers
        }
    }
}

enum OnboardingCopy {
    static let hookTitle = "What’s your watch worth?"
    static let hookSubtitle = "Find out in three taps. No account needed."
    static let hookAction = "Value my watch"
    static let hookDemo = "Look around with sample watches"
    /// Bundled values, not market data. Remove when a licensed price source ships.
    static let estimateLabel = "Sample estimate"
    static let revealCaption = "Sample estimate, not a live price."

    static func brandTitle(_ intent: WatchIntent) -> String {
        intent == .own ? "Who made your watch?" : "Whose watch do you want?"
    }

    static func intentSwitch(_ intent: WatchIntent) -> String {
        intent == .own ? "I don’t own a watch yet" : "I own a watch"
    }

    static func pickTitle(_ intent: WatchIntent, brand: String) -> String {
        intent == .own ? "Which \(brand) is it?" : "Which \(brand) do you want?"
    }

    static let notListed = "Mine isn’t listed"
    static let notListedNote = "We don’t have yours yet. You can add it by hand later. For now, pick one you want."

    static func revealAction(_ intent: WatchIntent) -> String {
        intent == .own ? "Add to my Collection" : "Save to my Wishlist"
    }

    static let priceTitle = "What did you pay for it?"
    static let priceSubtitle = "Only you see this. It shows your gain or loss."
    static let priceAction = "Save price"
    static let priceSkip = "I’ll add it later"

    static func priceResult(gainCents: Int) -> String {
        if gainCents == 0 { return "Worth what you paid" }
        let amount = CurrencyMath.formatUSD(cents: abs(gainCents))
        return gainCents > 0 ? "Up \(amount) since you bought it" : "Down \(amount) since you bought it"
    }

    static let goalTitle = "What matters most right now?"
    static let goalSubtitle = "Your answer sets your next step."

    static func planTitle(_ intent: WatchIntent) -> String {
        intent == .own ? "Your collection is started" : "Your first pick is saved"
    }

    static let planAction = "See plans"
    static let planNote = "Paid plans are next. Free holds 3 watches."
}
