import Foundation

struct OnboardingValidationCard: Hashable, Identifiable {
    var title: String
    var detail: String

    var id: String { title }
}

struct OnboardingValidationContent: Hashable {
    var eyebrow: String
    var title: String
    var body: String
    var cards: [OnboardingValidationCard]
    var sampleID: String
}

struct OnboardingPersonalizingStage: Hashable, Identifiable {
    var title: String
    var id: String { title }
}

enum OnboardingValidation {
    static func content(
        for id: OnboardingValidationID,
        answers: OnboardingAnswers
    ) -> OnboardingValidationContent {
        switch id {
        case .frustration:
            return frustrationContent(answers)
        case .buying:
            return buyingContent(answers)
        case .yearly:
            return yearlyContent(answers)
        }
    }

    static func personalizingStages(for answers: OnboardingAnswers) -> [OnboardingPersonalizingStage] {
        let goal = answers.yearlyCollectTarget ?? "your yearly goal"
        let owned = answers.watchCount ?? "your current collection"
        let buying = answers.buyLocation ?? "how you buy"
        let frustration = answers.primaryFrustration ?? "what slows collecting down"
        return [
            OnboardingPersonalizingStage(title: "Setting your yearly goal: \(goal)"),
            OnboardingPersonalizingStage(title: "Calibrating your vault for \(owned)"),
            OnboardingPersonalizingStage(title: "Matching \(buying.lowercased())"),
            OnboardingPersonalizingStage(title: "Noting \(frustration.lowercased())")
        ]
    }

    private static func frustrationContent(_ answers: OnboardingAnswers) -> OnboardingValidationContent {
        let selected = answers.frustrations
        let primary = selected.first ?? "Keeping the collection clear"
        let mapped = frustrationCopy(for: primary)
        var cards = selected.prefix(3).map { value in
            OnboardingValidationCard(title: value, detail: frustrationCopy(for: value).cardDetail)
        }
        if cards.isEmpty {
            cards = [
                OnboardingValidationCard(title: mapped.cardTitle, detail: mapped.cardDetail)
            ]
        }
        return OnboardingValidationContent(
            eyebrow: "Built around your collecting",
            title: mapped.title,
            body: mapped.body,
            cards: Array(cards),
            sampleID: SampleWatchCatalog.rolexSubmariner.id
        )
    }

    private static func buyingContent(_ answers: OnboardingAnswers) -> OnboardingValidationContent {
        let location = answers.buyLocation ?? "your usual channel"
        let frequency = answers.buyFrequency ?? "when a watch earns a spot"
        return OnboardingValidationContent(
            eyebrow: "Buying habits",
            title: buyingTitle(location: location, frequency: frequency),
            body: "You buy from \(location.lowercased()), \(frequency.lowercased()). Each add keeps cost, papers, and a sample value on the same card.",
            cards: [
                OnboardingValidationCard(title: location, detail: "Where the next watch usually comes from."),
                OnboardingValidationCard(title: frequency, detail: "How often a new piece enters the vault.")
            ],
            sampleID: SampleWatchCatalog.omegaSpeedmaster.id
        )
    }

    private static func yearlyContent(_ answers: OnboardingAnswers) -> OnboardingValidationContent {
        let target = answers.yearlyCollectTarget ?? "this year's list"
        let makers = answers.favoriteMakers
        let makerLine: String
        if makers.isEmpty {
            makerLine = "We'll keep recommendations close to the makers you already wear."
        } else if makers.count == 1 {
            makerLine = "We'll keep \(makers[0]) in view as you add pieces this year."
        } else {
            makerLine = "We'll keep \(makers.prefix(2).joined(separator: " and ")) in view as you add pieces this year."
        }
        return OnboardingValidationContent(
            eyebrow: "This year's vault",
            title: "A plan for \(target.lowercased())",
            body: makerLine,
            cards: [
                OnboardingValidationCard(title: target, detail: "Your collecting target for the year."),
                OnboardingValidationCard(
                    title: answers.priceRange ?? "Your typical range",
                    detail: "Used to frame value, not to lock a budget."
                )
            ],
            sampleID: SampleWatchCatalog.tudorBlackBay58.id
        )
    }

    private static func buyingTitle(location: String, frequency: String) -> String {
        switch (location, frequency) {
        case ("Authorized dealer", _):
            return "Keep dealer buys easy to verify"
        case ("Grey market", _):
            return "Grey-market prices need a second look"
        case ("Auction", _):
            return "Auction lots move fast. The vault should too"
        case ("Private sale", _):
            return "Private sales deserve a clean paper trail"
        default:
            return "One place for every way you buy"
        }
    }

    private static func frustrationCopy(for value: String) -> (title: String, body: String, cardTitle: String, cardDetail: String) {
        switch value {
        case "Tracking what my watches are worth":
            return (
                "Value should stay attached to the watch",
                "You said tracking worth is the hard part. Each piece you log keeps a private estimate and a simple history.",
                "Private value history",
                "Sample values stay labeled until a licensed source is chosen."
            )
        case "Knowing if a price is fair":
            return (
                "See the ask next to a sample value",
                "You want a fair-price check before you buy. Watch App puts the reference, cost, and estimate on one card.",
                "Price in context",
                "Compare what you paid with the current sample estimate."
            )
        case "Losing track of what I own":
            return (
                "One vault for every piece",
                "You lose track across photos and notes. Collection keeps brand, reference, cost, and wear in one list.",
                "The full list",
                "Every watch stays searchable, sortable, and private."
            )
        case "Finding the next watch":
            return (
                "Wishlist sits next to the collection",
                "The next watch should not live in a separate notes app. Rank targets, set a price, and move one in when you buy it.",
                "Ranked wishlist",
                "Target price and notes stay with the watch you want."
            )
        case "Keeping box and papers organized":
            return (
                "Box and papers stay on the watch",
                "You should not hunt through drawers to remember what came with a piece. Each watch keeps those badges on its profile.",
                "Box and papers",
                "Mark what you have when you add or edit a watch."
            )
        default:
            return (
                "A quieter way to collect",
                "We'll keep the vault focused on the watches you own, what they cost, and what they are worth.",
                "Private collection",
                "Values stay on this device until you choose to share."
            )
        }
    }
}
