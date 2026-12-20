import Foundation

struct OnboardingState: Codable, Hashable {
    var completed: Bool
    var currentStep: Step
    var answers: OnboardingAnswers
    var notificationPromptShown: Bool
    var usedDemoCollection: Bool

    var watchCountAnswer: String? {
        get { answers.watchCount }
        set { answers.watchCount = newValue }
    }

    var priceRangeAnswer: String? {
        get { answers.priceRange }
        set { answers.priceRange = newValue }
    }

    var favoriteMakers: [String] {
        get { answers.favoriteMakers }
        set { answers.favoriteMakers = newValue }
    }

    enum Step: String, Codable, Hashable, CaseIterable {
        case hook
        case watchCount
        case frustrations
        case validationFrustration
        case buyLocation
        case buyFrequency
        case validationBuying
        case priceRange
        case makers
        case yearlyTarget
        case validationYearly
        case personalizing
        case addWatch
        case building
        case aha
        case paywall
        case done
    }

    enum CodingKeys: String, CodingKey {
        case completed
        case currentStep
        case answers
        case watchCountAnswer
        case priceRangeAnswer
        case favoriteMakers
        case notificationPromptShown
        case usedDemoCollection
    }

    init(
        completed: Bool,
        currentStep: Step,
        answers: OnboardingAnswers,
        notificationPromptShown: Bool,
        usedDemoCollection: Bool
    ) {
        self.completed = completed
        self.currentStep = currentStep
        self.answers = answers
        self.notificationPromptShown = notificationPromptShown
        self.usedDemoCollection = usedDemoCollection
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        completed = try container.decodeIfPresent(Bool.self, forKey: .completed) ?? false
        currentStep = try container.decodeIfPresent(Step.self, forKey: .currentStep) ?? .hook
        notificationPromptShown = try container.decodeIfPresent(Bool.self, forKey: .notificationPromptShown) ?? false
        usedDemoCollection = try container.decodeIfPresent(Bool.self, forKey: .usedDemoCollection) ?? false

        if let stored = try container.decodeIfPresent(OnboardingAnswers.self, forKey: .answers) {
            answers = stored
        } else {
            answers = OnboardingAnswers(
                watchCount: try container.decodeIfPresent(String.self, forKey: .watchCountAnswer),
                priceRange: try container.decodeIfPresent(String.self, forKey: .priceRangeAnswer),
                favoriteMakers: try container.decodeIfPresent([String].self, forKey: .favoriteMakers) ?? []
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(completed, forKey: .completed)
        try container.encode(currentStep, forKey: .currentStep)
        try container.encode(answers, forKey: .answers)
        try container.encodeIfPresent(answers.watchCount, forKey: .watchCountAnswer)
        try container.encodeIfPresent(answers.priceRange, forKey: .priceRangeAnswer)
        try container.encode(answers.favoriteMakers, forKey: .favoriteMakers)
        try container.encode(notificationPromptShown, forKey: .notificationPromptShown)
        try container.encode(usedDemoCollection, forKey: .usedDemoCollection)
    }

    static let fresh = OnboardingState(
        completed: false,
        currentStep: .hook,
        answers: .empty,
        notificationPromptShown: false,
        usedDemoCollection: false
    )
}

struct OnboardingAnswers: Codable, Hashable {
    var watchCount: String?
    var frustrations: [String]
    var buyLocation: String?
    var buyFrequency: String?
    var priceRange: String?
    var favoriteMakers: [String]
    var yearlyCollectTarget: String?

    init(
        watchCount: String? = nil,
        frustrations: [String] = [],
        buyLocation: String? = nil,
        buyFrequency: String? = nil,
        priceRange: String? = nil,
        favoriteMakers: [String] = [],
        yearlyCollectTarget: String? = nil
    ) {
        self.watchCount = watchCount
        self.frustrations = frustrations
        self.buyLocation = buyLocation
        self.buyFrequency = buyFrequency
        self.priceRange = priceRange
        self.favoriteMakers = favoriteMakers
        self.yearlyCollectTarget = yearlyCollectTarget
    }

    enum CodingKeys: String, CodingKey {
        case watchCount
        case frustrations
        case buyLocation
        case buyFrequency
        case priceRange
        case favoriteMakers
        case yearlyCollectTarget
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        watchCount = try container.decodeIfPresent(String.self, forKey: .watchCount)
        frustrations = try container.decodeIfPresent([String].self, forKey: .frustrations) ?? []
        buyLocation = try container.decodeIfPresent(String.self, forKey: .buyLocation)
        buyFrequency = try container.decodeIfPresent(String.self, forKey: .buyFrequency)
        priceRange = try container.decodeIfPresent(String.self, forKey: .priceRange)
        favoriteMakers = try container.decodeIfPresent([String].self, forKey: .favoriteMakers) ?? []
        yearlyCollectTarget = try container.decodeIfPresent(String.self, forKey: .yearlyCollectTarget)
    }

    static let empty = OnboardingAnswers()

    static let watchCounts = ["None yet", "1", "2–5", "6–10", "More than 10"]
    static let frustrationsOptions = [
        "Tracking what my watches are worth",
        "Knowing if a price is fair",
        "Losing track of what I own",
        "Finding the next watch",
        "Keeping box and papers organized"
    ]
    static let buyLocations = [
        "Authorized dealer",
        "Grey market",
        "Auction",
        "Private sale",
        "A mix of these"
    ]
    static let buyFrequencies = [
        "Rarely",
        "About once a year",
        "A few times a year",
        "Almost every month"
    ]
    static let priceRanges: [(label: String, minCents: Int?, maxCents: Int?)] = [
        ("Under $1,000", nil, 100_000),
        ("$1,000 – $5,000", 100_000, 500_000),
        ("$5,000 – $15,000", 500_000, 1_500_000),
        ("$15,000+", 1_500_000, nil)
    ]
    static let makers = ["Rolex", "Omega", "Tudor", "Cartier", "Grand Seiko", "Seiko", "Other"]
    static let yearlyTargets = ["1 watch", "2–3 watches", "4–6 watches", "7 or more"]

    var primaryFrustration: String? {
        frustrations.first
    }

    mutating func toggleFrustration(_ value: String) {
        if let index = frustrations.firstIndex(of: value) {
            frustrations.remove(at: index)
        } else {
            frustrations.append(value)
        }
    }

    mutating func toggleMaker(_ value: String) {
        if let index = favoriteMakers.firstIndex(of: value) {
            favoriteMakers.remove(at: index)
        } else {
            favoriteMakers.append(value)
        }
    }
}
