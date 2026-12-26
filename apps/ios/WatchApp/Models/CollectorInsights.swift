import Foundation

/// How a collection compares with other watch owners.
/// Asmarq, "Wristwatch Survey (2025 Edition)", Japan, 1,000 people, October 15 to 20, 2025.
/// 631 of them own a watch. https://asmarq.co.jp/data/survey_watch_2025
struct OwnershipRank: Identifiable, Hashable {
    /// The survey groups 6 to 9 and 10 or more, so a larger count can't be ranked any finer.
    let minimum: Int

    /// People per 1,000 surveyed, by the smallest count in each survey group.
    private static let ownersPerThousand = [1: 359, 2: 154, 3: 63, 4: 21, 5: 15, 6: 13, 10: 6]
    private static let allOwners = ownersPerThousand.values.reduce(0, +)

    static let all = ownersPerThousand.keys.sorted().map(OwnershipRank.init(minimum:))
    static let source = "Asmarq, 2025. 631 owners in Japan, smartwatches included."

    static func forCount(_ count: Int) -> OwnershipRank {
        all.last { $0.minimum <= count } ?? all[0]
    }

    var id: Int { minimum }

    /// Everyone owns at least one, so one watch shows the share who own exactly one.
    var isSingle: Bool { minimum == 1 }

    var label: String { isSingle ? "1" : "\(minimum)+" }

    /// 30 means 3.0%.
    var percentTenths: Int {
        let owners = isSingle
            ? Self.ownersPerThousand[1, default: 0]
            : Self.ownersPerThousand.filter { $0.key >= minimum }.values.reduce(0, +)
        return Int((Double(owners) / Double(Self.allOwners) * 1_000).rounded())
    }

    var percent: String { Self.format(percentTenths) }
    var inOneHundred: Int { Int((Double(percentTenths) / 10).rounded()) }

    var headline: String { isSingle ? percent : "Top \(percent)" }
    var caption: String { isSingle ? "of watch owners have just one" : "of watch owners" }

    func title(isCollector: Bool) -> String {
        if isSingle {
            return isCollector ? "You’re one watch from the top \(Self.all[1].percent)" : "Most owners stop at one"
        }
        return isCollector
            ? "You own more watches than \(Self.format(1_000 - percentTenths)) of owners"
            : "\(minimum) or more puts you in the top \(percent)"
    }

    func detail(isCollector: Bool) -> String {
        if isSingle { return "A second watch puts you ahead of everyone who stopped at one." }
        let share = "About \(inOneHundred) in 100 watch owners \(inOneHundred == 1 ? "has" : "have") \(minimum) or more."
        guard isCollector else { return share }
        return share + (minimum < 4
            ? " Enough to rotate, and to forget what each one cost."
            : " That’s a lot of prices and papers to keep straight.")
    }

    private static func format(_ tenths: Int) -> String { String(format: "%.1f%%", Double(tenths) / 10) }
}

/// Time spent looking up prices, worked out from the collector's own two answers.
struct PriceCheckTime {
    let prices: Int
    let frequency: PriceCheckFrequency

    static let secondsPerCheck = [30, 60, 120]

    /// `nil` when the total is under an hour a year at a minute each. A small number makes no point.
    init?(answers: OnboardingAnswers) {
        guard let prices = answers.trackedPriceCount,
              let frequency = answers.priceCheckFrequency.flatMap(PriceCheckFrequency.init(rawValue:)) else { return nil }
        self.prices = prices
        self.frequency = frequency
        guard checks >= 60 else { return nil }
    }

    private var timesPerYear: Int {
        switch frequency {
        case .daily: return 365
        case .weekly: return 52
        case .monthly: return 12
        case .rarely: return 0
        }
    }

    var checks: Int { prices * timesPerYear }

    func minutes(secondsPerCheck: Int) -> Double { Double(checks * secondsPerCheck) / 60 }

    func amount(secondsPerCheck: Int) -> String {
        let minutes = minutes(secondsPerCheck: secondsPerCheck)
        let value = usesHours(minutes) ? minutes / 60 : minutes
        return value.formatted(.number.precision(.fractionLength(1)))
    }

    func unit(secondsPerCheck: Int) -> String {
        usesHours(minutes(secondsPerCheck: secondsPerCheck)) ? "hours a year" : "minutes a year"
    }

    var sum: String {
        let period: String
        switch frequency {
        case .daily: period = "days"
        case .weekly: period = "weeks"
        case .monthly: period = "months"
        case .rarely: period = "deals"
        }
        return "\(TrackedPrices.label(prices)) \(prices == 1 ? "price" : "prices") × \(timesPerYear) \(period)"
    }

    var title: String {
        let count = checks.formatted() + (prices >= TrackedPrices.range.upperBound ? "+" : "")
        return "That’s \(count) lookups a year"
    }

    static let detail = "TimeBox keeps every watch you own or want in one app, so you’re not juggling tabs."

    static func pace(_ seconds: Int) -> String { seconds < 60 ? "\(seconds) sec" : "\(seconds / 60) min" }

    private func usesHours(_ minutes: Double) -> Bool { minutes >= 60 }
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
        case .trackValue: return "Let’s put a number on your collection"
        case .sellRight: return "Know your number before you sell"
        case .fairPrice: return "Check the price before you pay it"
        case .nextGrail: return "Keep your next grail in sight"
        case .community: return "Show collectors what you wear"
        case .insurance: return "Have the record before you need it"
        case .boxAndPapers: return "Keep the full set together"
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
