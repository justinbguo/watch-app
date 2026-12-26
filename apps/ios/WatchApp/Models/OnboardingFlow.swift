import Foundation

/// Order of the onboarding screens: start from a favorite brand, scan one of its watches,
/// learn about the collector between interactive pitches, then set up the account and show the paywall.
enum OnboardingFlow {
    static let steps = steps(showsRatings: AppRatings.current != nil)

    static func steps(showsRatings: Bool) -> [OnboardingState.Step] {
        allSteps.filter { $0 != .ratings || showsRatings }
    }

    private static let allSteps: [OnboardingState.Step] = [
        .hook, .favoriteBrand, .brandInsight, .scanTry, .scanResult,
        .collectionYears, .watchCount, .watchCountInsight,
        .collectionWorth, .priceAlerts, .priceCheckFrequency, .trackedPrices,
        .community, .ratings, .name, .birthday, .birthYear, .collectorGoal,
        .personalizing, .paywall, .done
    ]

    static func next(after step: OnboardingState.Step, answers: OnboardingAnswers = .empty) -> OnboardingState.Step? {
        guard let index = steps.firstIndex(of: step) else { return nil }
        return steps[(index + 1)...].first { !skips($0, answers: answers) }
    }

    /// The newest birth years open before anyone writes their fact.
    private static func skips(_ step: OnboardingState.Step, answers: OnboardingAnswers) -> Bool {
        guard step == .birthYear, let birthday = answers.birthday else { return false }
        return BirthYearFact.forYear(birthday.year) == nil
    }

    /// Setup runs while personalizing, so nothing after that goes back.
    static func previous(before step: OnboardingState.Step, answers: OnboardingAnswers = .empty) -> OnboardingState.Step? {
        guard showsProgress(step), let index = steps.firstIndex(of: step) else { return nil }
        return steps[..<index].last { !skips($0, answers: answers) }
    }

    static func showsProgress(_ step: OnboardingState.Step) -> Bool {
        ![.hook, .personalizing, .paywall, .done].contains(step)
    }

    static func progress(for step: OnboardingState.Step) -> Double {
        let tracked = steps.filter(showsProgress)
        guard let index = tracked.firstIndex(of: step) else { return 0 }
        return Double(index + 1) / Double(tracked.count)
    }

    /// Where a relaunch resumes. Steps from older versions restart, and steps after
    /// the brand question go back to it when its answer is missing.
    static func resumeStep(_ saved: OnboardingState.Step, answers: OnboardingAnswers) -> OnboardingState.Step {
        guard saved != .done, let index = steps.firstIndex(of: saved) else { return .hook }
        if answers.resolvedFavoriteBrand == nil,
           let brand = steps.firstIndex(of: .favoriteBrand), index > brand {
            return .favoriteBrand
        }
        if saved == .watchCountInsight, CollectionSize.count(from: answers.watchCount) == nil { return .watchCount }
        if saved == .birthYear, answers.birthday.flatMap({ BirthYearFact.forYear($0.year) }) == nil { return .birthday }
        return saved
    }
}

/// What the ratings screen shows.
struct AppRatings {
    struct Review: Identifiable {
        let id: Int
        let stars: Int
        let quote: String
        let author: String
    }

    /// 48 means 4.8 stars.
    let averageTenths: Int
    let reviews: [Review]
    let isSample: Bool

    /// Real App Store ratings only. Release builds skip the screen while this is `nil`.
    static let published: AppRatings? = nil

    static var current: AppRatings? {
        #if DEBUG
        published ?? sample
        #else
        published
        #endif
    }

    static let sample = AppRatings(
        averageTenths: 48,
        reviews: [
            Review(id: 0, stars: 5, quote: "I finally know what my collection is worth.", author: "Sample review"),
            Review(id: 1, stars: 5, quote: "Scanned my whole watch box in one evening.", author: "Sample review"),
            Review(id: 2, stars: 4, quote: "The first place I check before I trade.", author: "Sample review")
        ],
        isSample: true
    )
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

    struct Tier: Identifiable, Hashable {
        let id: String
        let rangeLabel: String
        let topPercent: Int
        let heightFraction: CGFloat
        let title: String
        let body: String
    }

    static let tiers: [Tier] = [
        Tier(
            id: "1",
            rangeLabel: "1",
            topPercent: 75,
            heightFraction: 0.28,
            title: "Every collection starts with one",
            body: "Log your first piece, track its value, and see where the box goes from here."
        ),
        Tier(
            id: "2-3",
            rangeLabel: "2–3",
            topPercent: 50,
            heightFraction: 0.44,
            title: "You’re in the top 50% of collectors",
            body: "Most people stop at one watch. Two or three is where a real rotation starts."
        ),
        Tier(
            id: "4-6",
            rangeLabel: "4–6",
            topPercent: 30,
            heightFraction: 0.60,
            title: "You’re in the top 30% of collectors",
            body: "At this size, keeping track of what you paid and what each piece is worth actually matters."
        ),
        Tier(
            id: "7-11",
            rangeLabel: "7–11",
            topPercent: 15,
            heightFraction: 0.76,
            title: "You’re in the top 15% of collectors",
            body: "You’re well past a casual rotation. TimeBox keeps every ref, box, and price in one place."
        ),
        Tier(
            id: "12-19",
            rangeLabel: "12–19",
            topPercent: 5,
            heightFraction: 0.90,
            title: "You’re in the top 5% of collectors",
            body: "Few collectors build a box this deep. Know your total number before you insure, trade, or sell."
        ),
        Tier(
            id: "20+",
            rangeLabel: "20+",
            topPercent: 1,
            heightFraction: 1.0,
            title: "You’re in the top 1% of collectors",
            body: "A full 20-slot box puts you in rare company. Keep every ref, cost basis, and note organized."
        )
    ]

    static func tier(for count: Int) -> Tier {
        switch count {
        case ..<2: return tiers[0]
        case 2...3: return tiers[1]
        case 4...6: return tiers[2]
        case 7...11: return tiers[3]
        case 12...19: return tiers[4]
        default: return tiers[5]
        }
    }
}

/// The bezel question. The last click means "50 or more".
enum TrackedPrices {
    static let range = 0...50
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

enum WatchIntent: String, Codable, Hashable {
    case own
    case want
}

/// Raw values are stored in onboarding answers. Changing one drops the saved answer.
enum CollectorGoal: String, CaseIterable, Identifiable {
    case trackValue = "Track what my collection is worth"
    case sellRight = "Know when to sell"
    case fairPrice = "Know if a price is fair"
    case nextGrail = "Find the next grail"
    case community = "Meet other collectors"
    case insurance = "Keep a record for insurance"
    case boxAndPapers = "Keep box and papers organized"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .trackValue: return "chart.line.uptrend.xyaxis"
        case .sellRight: return "dollarsign.circle"
        case .fairPrice: return "tag"
        case .nextGrail: return "magnifyingglass"
        case .community: return "person.2"
        case .insurance: return "checkmark.shield"
        case .boxAndPapers: return "shippingbox"
        }
    }
}

enum OnboardingCopy {
    static let hookTitle = "Every watch you own, in one place"
    static let hookSubtitle = "Track what they’re worth, know when to sell, and share your box."
    static let hookAction = "Get started"
    static let appleFailed = "Apple sign-in didn’t work. Try again."

    static let scanTitle = "Scan a watch"
    static func scanSubtitle(brand: String, hasChoice: Bool) -> String {
        "Try it on a sample from \(brand)." + (hasChoice ? " Swipe to pick one." : "")
    }
    static let scanAction = "Scan this watch"
    static let scanStages = ["Reading the dial", "Matching the reference", "Pulling price history"]
    static let scanMatched = "Found it"

    static let yearsTitle = "How long have you been collecting?"
    static let sizeTitle = "How big is your collection?"
    static let sizeSubtitle = "Slide across the box to fill it."
    static let sizeInsightNote = "Estimated across watch collectors."

    /// Bundled values, not market data. Remove when a licensed price source ships.
    static let estimateLabel = "Sample estimate"
    static let gainLabel = "Sample, 1 year"
    static let revealCaption = "Sample estimate, not a live price."

    static let brandTitle = "What’s your favorite brand?"
    static let brandNote = "Brand average. Sample figures, not live prices."

    static func brandHeadline(_ brand: String, tenths: Int) -> String {
        let percent = String(format: "%.1f%%", Double(abs(tenths)) / 10)
        return "\(brand) is \(tenths < 0 ? "down" : "up") \(percent) in a year"
    }

    static let worthTitle = "There’s money sitting in your watch box"
    static let worthSubtitle = "Tap to add them up. Know your number before you sell, trade, or insure."
    /// BCG, "Luxury Preowned Watches, Your Time Has Come", March 2023.
    static let marketFigure = "$22 billion"
    static let marketDetail = "of pre-owned watches sold in 2021"
    static let marketSource = "Source: BCG, 2023"

    static let alertsTitle = "Buy low. Sell high."
    static let alertsSubtitle = "Timing a buy or sale can save thousands. Price alerts ping you when a watch hits your number."

    static let frequencyTitle = "How often do you check watch prices?"
    static let trackedTitle = "How many prices do you usually track?"
    static let trackedSubtitle = "Turn the bezel."

    static let communityTitle = "Meet people who get it"
    static let communitySubtitle = "Wrist shots, watch talk, and real collections. Full Feed unlocks when 3 friends join."

    static let ratingsTitle = "What collectors say"
    static let ratingsSubtitle = "Ratings and reviews from the App Store."
    static let ratingsSampleSubtitle = "Sample ratings. App Store reviews will replace them."

    static let nameTitle = "Claim your username"
    static let nameSubtitle = "How other collectors find you."
    static let nameAction = "Claim it"

    static func usernameNote(_ username: String, isTaken: Bool) -> String {
        if username.isEmpty { return "Letters, numbers, dots, and underscores." }
        if username.count < Username.length.lowerBound { return "Use at least \(Username.length.lowerBound) characters." }
        return isTaken ? "@\(username) is taken. Try another." : "You’ll show up as @\(username)."
    }

    static let birthdayTitle = "When’s your birthday?"
    static let birthdaySubtitle = "We’ll pull up a watch from your birth year. Never shown on your profile."
    static let birthdayAction = "Show my year"

    static let goalTitle = "What are you here for?"
    static let goalSubtitle = "We’ll set up TimeBox around it."

    static let readyStatus = "Your TimeBox is ready"
    static let personalizingTitle = "Setting up your TimeBox"

    static func readyTitle(name: String?) -> String {
        guard let first = name?.split(separator: " ").first else { return "You’re all set" }
        return "You’re all set, \(first)"
    }

    /// Each line names something the app does with the answers.
    static func personalizingStages(answers: OnboardingAnswers) -> [String] {
        var stages = ["Saving your preferences"]
        if let brand = answers.resolvedFavoriteBrand { stages.append("Pulling \(brand) market data") }
        stages.append("Setting up your watch box")
        return stages
    }

    /// The collector's own answers, shown as they land in the setup.
    static func personalizingFacts(answers: OnboardingAnswers, handle: String?) -> [String] {
        let count = CollectionSize.count(from: answers.watchCount)
        let size: String? = count.map { $0 == 0 ? "First watch ahead" : "\(CollectionSize.answer($0)) \($0 == 1 ? "watch" : "watches")" }
        let tracked: String? = answers.trackedPriceCount.map { "\(TrackedPrices.label($0)) \($0 == 1 ? "price" : "prices")" }
        return [handle, answers.resolvedFavoriteBrand, size, answers.collectionYears, tracked, answers.collectorGoal].compactMap { $0 }
    }
}
