import Foundation

/// Order of the onboarding screens: show the product, learn about the collector between
/// interactive pitches, then set up the account and show the paywall.
enum OnboardingFlow {
    static let steps: [OnboardingState.Step] = [
        .hook, .scanTry, .scanResult,
        .collectionYears, .watchCount, .favoriteBrand, .pickWatch, .reveal,
        .collectionWorth, .priceAlerts, .priceCheckFrequency, .trackedPrices,
        .community, .name, .age, .collectorGoal,
        .personalizing, .paywall, .done
    ]

    static func next(after step: OnboardingState.Step) -> OnboardingState.Step? {
        guard let index = steps.firstIndex(of: step), index + 1 < steps.count else { return nil }
        return steps[index + 1]
    }

    /// The watch is saved while personalizing, so nothing after that goes back.
    static func previous(before step: OnboardingState.Step) -> OnboardingState.Step? {
        guard showsProgress(step), let index = steps.firstIndex(of: step), index > 0 else { return nil }
        return steps[index - 1]
    }

    static func showsProgress(_ step: OnboardingState.Step) -> Bool {
        ![.hook, .personalizing, .paywall, .done].contains(step)
    }

    static func progress(for step: OnboardingState.Step) -> Double {
        let tracked = steps.filter(showsProgress)
        guard let index = tracked.firstIndex(of: step) else { return 0 }
        return Double(index + 1) / Double(tracked.count)
    }

    /// Where a relaunch resumes. Steps from older versions restart, and steps whose watch is
    /// missing go back to a screen that can still be answered.
    static func resumeStep(_ saved: OnboardingState.Step, answers: OnboardingAnswers) -> OnboardingState.Step {
        guard saved != .done, let index = steps.firstIndex(of: saved) else { return .hook }
        for (step, isMissing) in [
            (OnboardingState.Step.favoriteBrand, answers.resolvedFavoriteBrand == nil),
            (.pickWatch, answers.firstWatch == nil)
        ] {
            if isMissing, let needed = steps.firstIndex(of: step), index > needed { return step }
        }
        return saved
    }
}

/// Raw values are stored in onboarding answers.
enum CollectingYears: String, CaseIterable {
    case starting = "Just starting"
    case few = "1 to 3 years"
    case several = "4 to 10 years"
    case long = "More than 10 years"
}

/// Raw values are stored in onboarding answers.
enum PriceCheckFrequency: String, CaseIterable {
    case daily = "Every day"
    case weekly = "Every week"
    case monthly = "Every month"
    case rarely = "Only when I buy or sell"
}

/// The watch box question. A full box means "20 or more".
enum CollectionSize {
    static let slots = 20

    static func answer(_ count: Int) -> String { count >= slots ? "20+" : "\(count)" }
    static func count(from answer: String?) -> Int? { answer.flatMap { Int($0.filter(\.isNumber)) } }
}

/// The bezel question. The last click means "50 or more".
enum TrackedPrices {
    static let range = 1...50
    static let start = 5
    static let degreesPerClick = 12.0

    static func label(_ count: Int) -> String { count >= range.upperBound ? "50+" : "\(count)" }

    /// Shortest signed turn between two touch angles, so crossing 180 degrees never jumps.
    static func turn(from old: Double, to new: Double) -> Double {
        var delta = (new - old).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return delta
    }
}

enum Username {
    static let length = 3...20

    static func cleaned(_ raw: String) -> String {
        let allowed = raw.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "_") }
        return String(allowed.prefix(length.upperBound))
    }

    static func suggestion(for name: String) -> String {
        let plain = name.folding(options: .diacriticInsensitive, locale: nil)
        return cleaned(plain.split(separator: " ").joined(separator: "."))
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
    static let hookTitle = "Every watch you own, in one place"
    static let hookSubtitle = "See what they’re worth, know when to sell, and share them with other collectors."
    static let hookAction = "Get started"
    static let hookNoAccount = "Continue without an account"
    static let appleFailed = "Apple sign-in didn’t work. Try again, or continue without an account."
    static let hookDemo = "Look around with sample watches"

    static let scanTitle = "Scan a watch"
    static let scanSubtitle = "Try it on a sample. Swipe to pick one."
    static let scanAction = "Scan this watch"
    static let scanStages = ["Reading the dial", "Matching the reference", "Building its price history"]
    static let scanResultAction = "Now let’s find yours"

    static let yearsTitle = "How long have you been collecting?"
    static let sizeTitle = "How big is your collection?"
    static let sizeSubtitle = "Slide across the box to fill it."
    static let sizeNone = "I don’t own a watch yet"

    /// Bundled values, not market data. Remove when a licensed price source ships.
    static let estimateLabel = "Sample estimate"
    static let revealCaption = "Sample estimate, not a live price."

    static func brandTitle(_ intent: WatchIntent) -> String {
        intent == .own ? "Who made your favorite?" : "Whose watch do you want?"
    }

    static func intentSwitch(_ intent: WatchIntent) -> String {
        intent == .own ? "I don’t own a watch yet" : "I own a watch"
    }

    static func pickTitle(_ intent: WatchIntent, brand: String) -> String {
        intent == .own ? "Which \(brand) is it?" : "Which \(brand) do you want?"
    }

    static let notListed = "Mine isn’t listed"
    static let notListedNote = "We don’t have yours yet. You can add it by hand later. For now, pick one you want."

    /// The money line under the value. A falling price is the buyer's good news.
    static func yearChange(cents: Int, intent: WatchIntent) -> String {
        let dollars = Int((Double(abs(cents)) / 100).rounded())
        let amount = CurrencyMath.formatUSD(cents: dollars * 100)
        if dollars == 0 { return "Held its value over the past year" }
        if cents > 0 { return "Up \(amount) in a year" }
        return intent == .want ? "\(amount) cheaper than a year ago" : "Down \(amount) in a year"
    }

    static func revealAction(_ intent: WatchIntent) -> String {
        intent == .own ? "Add to my Collection" : "Save to my Wishlist"
    }

    static let worthTitle = "You could be sitting on more value than you think"
    static let worthSubtitle = "Tap watches to add them up. Know your number before you sell, trade, or insure."
    /// BCG, "Luxury Preowned Watches, Your Time Has Come", March 2023.
    static let marketFigure = "$22 billion"
    static let marketDetail = "of pre-owned watches sold in 2021"
    static let marketSource = "Source: BCG, 2023"

    static let alertsTitle = "Buy low. Sell high.\nCatch the deals."
    static let alertsSubtitle = "The right moment can be worth thousands. Price alerts tell you when a watch hits your number."

    static let frequencyTitle = "How often do you check watch prices?"
    static let trackedTitle = "How many prices would you track?"
    static let trackedSubtitle = "Turn the bezel."

    static let communityTitle = "Meet people who get it"
    static let communitySubtitle = "Post wrist shots, follow collectors, and talk watches. The full Feed opens when three friends join."

    static let nameTitle = "Claim your username"
    static let nameSubtitle = "It’s how other collectors find you."
    static let nameAction = "Claim it"
    static let skip = "Skip"

    static func usernameNote(_ username: String, isTaken: Bool) -> String {
        if username.isEmpty { return "Letters, numbers, dots, and underscores." }
        if username.count < Username.length.lowerBound { return "Use at least \(Username.length.lowerBound) characters." }
        return isTaken ? "@\(username) is taken. Try another." : "You’ll show up as @\(username)."
    }

    static let ageTitle = "How old are you?"
    static let ageSubtitle = "It helps us learn who collects. It never shows on your profile."
    static let ageSkip = "Prefer not to say"

    static let goalTitle = "What matters most right now?"
    static let goalSubtitle = "Your answer sets your next step."

    static let personalizingTitle = "Personalizing your TimeBox"

    static func readyTitle(name: String?) -> String {
        guard let first = name?.split(separator: " ").first else { return "You’re all set" }
        return "You’re all set, \(first)"
    }

    /// Each line names something the app really does with the answers.
    static func personalizingItems(answers: OnboardingAnswers, handle: String?) -> [String] {
        var items: [String] = []
        if let watch = answers.firstWatch {
            items.append(answers.watchIntent == .own
                ? "Adding your \(watch.model)"
                : "Saving the \(watch.model) to your Wishlist")
        }
        if let brand = answers.resolvedFavoriteBrand { items.append("Finding more \(brand) for you") }
        if let handle { items.append("Setting up \(handle)") }
        items.append("Choosing your first steps")
        return items
    }
}
