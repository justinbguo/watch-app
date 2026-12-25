import Foundation

/// Order of the onboarding screens. Price and goal only apply to a watch the collector owns:
/// wanting a watch already answers the goal question.
enum OnboardingFlow {
    static func steps(for answers: OnboardingAnswers) -> [OnboardingState.Step] {
        var steps: [OnboardingState.Step] = [.hook, .favoriteBrand, .pickWatch, .reveal]
        if answers.watchIntent == .own {
            steps += [.purchasePrice, .collectorGoal]
        }
        if !answers.hasAppleName { steps.append(.name) }
        return steps + [.age, .plan, .paywall, .done]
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

/// Raw values are stored and sent with `onboarding_step_completed`.
enum AgeRange: String, Codable, CaseIterable, Identifiable {
    case under18 = "under_18"
    case from18 = "18_24"
    case from25 = "25_34"
    case from35 = "35_44"
    case from45 = "45_54"
    case from55 = "55_plus"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .under18: return "Under 18"
        case .from18: return "18 to 24"
        case .from25: return "25 to 34"
        case .from35: return "35 to 44"
        case .from45: return "45 to 54"
        case .from55: return "55 or older"
        }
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
    static let hookSubtitle = "Pick it and see its value in seconds."
    static let hookAction = "Value my watch"
    static let hookNoAccount = "Continue without an account"
    static let appleFailed = "Apple sign-in didn’t work. Try again, or continue without an account."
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

    static let nameTitle = "What should we call you?"
    static let nameSubtitle = "It shows on your profile. You can change it later."
    static let nameAction = "Save name"
    static let skip = "Skip"

    static let ageTitle = "How old are you?"
    static let ageSubtitle = "It helps us learn who collects. It never shows on your profile."
    static let ageSkip = "Prefer not to say"

    static func planTitle(_ intent: WatchIntent, name: String?) -> String {
        let title = intent == .own ? "your collection is started" : "your first pick is saved"
        guard let first = name?.split(separator: " ").first else {
            return title.prefix(1).uppercased() + title.dropFirst()
        }
        return "\(first), \(title)"
    }

    static let planAction = "See plans"
    static let planNote = "Paid plans are next. Free holds 3 watches."
}
