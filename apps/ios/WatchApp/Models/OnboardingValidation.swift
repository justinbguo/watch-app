import Foundation

struct OnboardingValidationCard: Hashable, Identifiable {
    var title: String
    var detail: String

    var id: String { title }
}

struct OnboardingValidationContent: Hashable {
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
        let brand = answers.resolvedFavoriteBrand ?? "your favorite maker"
        let years = answers.collectionYears ?? "your collecting years"
        let frequency = answers.priceCheckFrequency ?? "how often you check prices"
        let buying = answers.resolvedBuyLocations.first ?? "how you buy"
        return [
            OnboardingPersonalizingStage(title: "Matching scans to \(brand)."),
            OnboardingPersonalizingStage(title: "Tuning the collection for \(years.lowercased())."),
            OnboardingPersonalizingStage(title: "Setting price checks to \(frequency.lowercased())."),
            OnboardingPersonalizingStage(title: "Noting where you buy: \(buying).")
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
            title: mapped.title,
            body: mapped.body,
            cards: Array(cards),
            sampleID: SampleWatchCatalog.rolexSubmariner.id
        )
    }

    private static func buyingContent(_ answers: OnboardingAnswers) -> OnboardingValidationContent {
        let location = answers.resolvedBuyLocations.first ?? "your usual marketplace"
        let frequency = answers.buyFrequency ?? "when a watch earns a spot"
        return OnboardingValidationContent(
            title: buyingTitle(location: location),
            body: "You usually buy from \(location), \(frequency.lowercased()). Each add keeps cost, papers, and value on the same watch.",
            cards: [
                OnboardingValidationCard(title: location, detail: "Where the next watch usually comes from."),
                OnboardingValidationCard(title: frequency, detail: "How often a new piece enters the collection.")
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
            title: "A plan for \(target)",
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

    private static func buyingTitle(location: String) -> String {
        switch location {
        case "Authorized Dealer":
            return "Keep dealer buys easy to verify"
        case "Chrono24", "Bezel", "Grailzee":
            return "Marketplace prices need a second look"
        case "eBay", "Whatnot":
            return "Fast listings deserve a clean paper trail"
        case "Reddit", "Reddit r/watchexchange":
            return "Private sales deserve a clean paper trail"
        case "The 1916 Company":
            return "Keep pre-owned buys easy to verify"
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
                "Each watch keeps its own estimate, so the collection total stays honest."
            )
        case "Knowing if a price is fair":
            return (
                "See the ask next to a current value",
                "You want a fair-price check before you buy. Watch App puts the reference, cost, and estimate on one card.",
                "Price in context",
                "Compare what you paid with the current estimate."
            )
        case "Losing track of what I own":
            return (
                "One collection for every piece",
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
                "We'll keep the collection focused on the watches you own, what they cost, and what they are worth.",
                "Private collection",
                "Values stay on this device until you choose to share."
            )
        }
    }
}
