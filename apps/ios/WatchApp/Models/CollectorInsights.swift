import Foundation

/// Where a collection size sits among watch owners.
/// Asmarq, "Wristwatch Survey (2025 Edition)", Japan, 1,000 people, October 15 to 20, 2025.
/// 631 of them own a watch. https://asmarq.co.jp/data/survey_watch_2025
struct OwnershipRank: Equatable {
    let count: Int
    /// One watch has nobody below it, so it shows what the second one does.
    let isNextWatch: Bool

    init(watches: Int) {
        count = max(watches, 2)
        isNextWatch = watches < 2
    }

    /// Owners per 1,000 surveyed with at least this many watches, out of 631 with any.
    private static let ownersAtLeast: [Int: Double] = [2: 272, 3: 118, 4: 55, 5: 34, 6: 19, 10: 6]
    private static let allOwners = 631.0

    /// The survey groups 6 to 9, and 10 or more. A power curve through its 6 and 10 points
    /// estimates every other count from 7 up.
    var share: Double {
        if let owners = Self.ownersAtLeast[count] { return owners / Self.allOwners }
        let six = Self.ownersAtLeast[6, default: 0] / Self.allOwners
        let ten = Self.ownersAtLeast[10, default: 0] / Self.allOwners
        let slope = log(six / ten) / log(10.0 / 6)
        return six * pow(6 / Double(count), slope)
    }

    /// Two decimals under 1%, so 12 and 15 watches don't read the same.
    var percent: String { String(format: share < 0.01 ? "%.2f%%" : "%.1f%%", share * 100) }

    var litCircles: Int { max(Int((share * 100).rounded()), 1) }

    var title: String {
        isNextWatch
            ? "Your second watch puts you in the top \(percent) of watch collectors"
            : "\(count) or more watches puts you in the top \(percent) of watch collectors"
    }

    var detail: String {
        if share < 0.01 { return "Fewer than 1 in 100 collectors own \(count) or more." }
        return "About \(litCircles) in 100 collectors \(litCircles == 1 ? "owns" : "own") \(count) or more."
    }
}

/// A year of price lookups for the number of prices the collector tracks.
struct PriceCheckTime {
    let prices: Int

    /// Assumed for everyone and printed on the slide.
    static let timesPerWeek = 2
    static let minutesPerLookup = 5

    /// `nil` when there is nothing to add up.
    init?(answers: OnboardingAnswers) {
        guard let prices = answers.trackedPriceCount, prices > 0 else { return nil }
        self.prices = prices
    }

    private var plus: String { prices >= TrackedPrices.range.upperBound ? "+" : "" }

    var lookups: Int { prices * Self.timesPerWeek * 52 }
    var hours: Double { Double(lookups * Self.minutesPerLookup) / 60 }
    var lookupsLabel: String { lookups.formatted() + plus }
    var title: String {
        "You spend \(hours.formatted(.number.precision(.fractionLength(0...1))))\(plus) hours a year checking prices"
    }

    var assumption: String {
        "\(TrackedPrices.label(prices)) \(prices == 1 ? "price" : "prices"), twice a week, \(Self.minutesPerLookup) minutes each"
    }

    static let detail = "TimeBox puts them all on one screen."
}

/// The first steps Collection will really show for a goal.
struct GoalPlan {
    let goal: CollectorGoal
    let steps: [SetupChecklist.Item]

    init?(answers: OnboardingAnswers) {
        guard let goal = answers.goal else { return nil }
        self.goal = goal
        let ownsOne = CollectionSize.count(from: answers.watchCount) == 1
        let items = SetupChecklist.make(intent: answers.watchIntent, goal: goal, progress: .init()).items
        steps = Array(items.filter { !(ownsOne && $0.step == .addSecondWatch) }.prefix(3))
    }

    var title: String {
        switch goal {
        case .trackValue: return "See what your collection is worth"
        case .sellRight: return "See your gain before you sell"
        case .fairPrice: return "Compare the asking price before you buy"
        case .nextGrail: return "Save your next grail with a target price"
        case .community: return "Show collectors what you wear"
        case .insurance: return "Keep a record for your insurer"
        case .boxAndPapers: return "Track which watches have box and papers"
        }
    }

    var detail: String {
        switch goal {
        case .trackValue, .sellRight: return "Add what you paid, and TimeBox works out the gain or loss on every watch."
        case .fairPrice: return "Save the watch, set your target, and compare it with the asking price."
        case .nextGrail: return "Save it with a target price and notes, then move it to your collection when it’s yours."
        case .community: return "Your watches, wrist shots, and posts all live on your profile."
        case .insurance: return "Each watch holds its reference, what you paid, and whether you have the box and papers."
        case .boxAndPapers: return "Mark the box and papers on each watch, so you know which sets are complete."
        }
    }
}
