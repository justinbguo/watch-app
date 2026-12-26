import Foundation

struct OnboardingState: Codable, Hashable {
    var completed: Bool
    var currentStep: Step
    var answers: OnboardingAnswers
    var notificationPromptShown: Bool
    var usedDemoCollection: Bool
    var setupDismissed: Bool
    /// Set when onboarding ends and cleared when the first-run tour closes.
    var tourPending = false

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
        case scanTry
        case scanResult
        case collectionYears
        case watchCount
        case watchCountInsight
        case favoriteBrand
        case brandInsight
        case collectionWorth
        case priceAlerts
        case priceCheckFrequency
        case trackedPrices
        case priceTimeInsight
        case community
        case ratings
        case name
        case birthday
        case birthYear
        case collectorGoal
        case goalPlan
        case personalizing
        case paywall
        case done
        // Legacy steps kept so older local stores still decode.
        case age
        case pickWatch
        case reveal
        case purchasePrice
        case plan
        case buyLocation
        case scanIdentifying
        case socialProof
        case frustrations
        case validationFrustration
        case buyFrequency
        case validationBuying
        case priceRange
        case makers
        case yearlyTarget
        case validationYearly
        case addWatch
        case building
        case aha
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
        case setupDismissed
        case tourPending
    }

    init(
        completed: Bool,
        currentStep: Step,
        answers: OnboardingAnswers,
        notificationPromptShown: Bool,
        usedDemoCollection: Bool,
        setupDismissed: Bool = false
    ) {
        self.completed = completed
        self.currentStep = currentStep
        self.answers = answers
        self.notificationPromptShown = notificationPromptShown
        self.usedDemoCollection = usedDemoCollection
        self.setupDismissed = setupDismissed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        completed = try container.decodeIfPresent(Bool.self, forKey: .completed) ?? false
        currentStep = try container.decodeIfPresent(Step.self, forKey: .currentStep) ?? .hook
        notificationPromptShown = try container.decodeIfPresent(Bool.self, forKey: .notificationPromptShown) ?? false
        usedDemoCollection = try container.decodeIfPresent(Bool.self, forKey: .usedDemoCollection) ?? false
        setupDismissed = try container.decodeIfPresent(Bool.self, forKey: .setupDismissed) ?? false
        tourPending = try container.decodeIfPresent(Bool.self, forKey: .tourPending) ?? false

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
        try container.encode(setupDismissed, forKey: .setupDismissed)
        try container.encode(tourPending, forKey: .tourPending)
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
    var buyLocations: [String]
    var buyFrequency: String?
    var priceRange: String?
    var favoriteMakers: [String]
    var yearlyCollectTarget: String?
    var collectorGoal: String?
    var favoriteBrand: String?
    var collectionYears: String?
    var priceCheckFrequency: String?
    var watchIntent: WatchIntent
    /// Legacy. Older versions picked and saved a watch during onboarding.
    var firstWatchID: String?
    var firstWatchCostCents: Int?
    var firstWatchSaved: Bool
    var name: String?
    /// Apple rejects apps that ask for a name it already shared, so only the username is asked.
    var hasAppleName: Bool
    var birthday: Birthday?
    /// Demand for price alerts. Nothing reads it yet: alerts wait for live prices.
    var trackedPriceCount: Int?

    init(
        watchCount: String? = nil,
        frustrations: [String] = [],
        buyLocation: String? = nil,
        buyLocations: [String] = [],
        buyFrequency: String? = nil,
        priceRange: String? = nil,
        favoriteMakers: [String] = [],
        yearlyCollectTarget: String? = nil,
        collectorGoal: String? = nil,
        favoriteBrand: String? = nil,
        collectionYears: String? = nil,
        priceCheckFrequency: String? = nil,
        watchIntent: WatchIntent = .own,
        firstWatchID: String? = nil,
        firstWatchCostCents: Int? = nil,
        firstWatchSaved: Bool = false,
        name: String? = nil,
        hasAppleName: Bool = false,
        birthday: Birthday? = nil,
        trackedPriceCount: Int? = nil
    ) {
        self.watchCount = watchCount
        self.frustrations = frustrations
        self.buyLocation = buyLocation
        self.buyLocations = buyLocations
        self.buyFrequency = buyFrequency
        self.priceRange = priceRange
        self.favoriteMakers = favoriteMakers
        self.yearlyCollectTarget = yearlyCollectTarget
        self.collectorGoal = collectorGoal
        self.favoriteBrand = favoriteBrand ?? favoriteMakers.first
        self.collectionYears = collectionYears
        self.priceCheckFrequency = priceCheckFrequency
        self.watchIntent = watchIntent
        self.firstWatchID = firstWatchID
        self.firstWatchCostCents = firstWatchCostCents
        self.firstWatchSaved = firstWatchSaved
        self.name = name
        self.hasAppleName = hasAppleName
        self.birthday = birthday
        self.trackedPriceCount = trackedPriceCount
        if self.favoriteMakers.isEmpty, let favoriteBrand = self.favoriteBrand {
            self.favoriteMakers = [favoriteBrand]
        }
    }

    enum CodingKeys: String, CodingKey {
        case watchCount
        case frustrations
        case buyLocation
        case buyLocations
        case buyFrequency
        case priceRange
        case favoriteMakers
        case yearlyCollectTarget
        case collectorGoal
        case favoriteBrand
        case collectionYears
        case priceCheckFrequency
        case watchIntent
        case firstWatchID
        case firstWatchCostCents
        case firstWatchSaved
        case name
        case hasAppleName
        case birthday
        case trackedPriceCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        watchCount = try container.decodeIfPresent(String.self, forKey: .watchCount)
        frustrations = try container.decodeIfPresent([String].self, forKey: .frustrations) ?? []
        buyLocation = try container.decodeIfPresent(String.self, forKey: .buyLocation)
        buyLocations = try container.decodeIfPresent([String].self, forKey: .buyLocations) ?? []
        if buyLocations.isEmpty, let buyLocation {
            buyLocations = [buyLocation]
        }
        buyFrequency = try container.decodeIfPresent(String.self, forKey: .buyFrequency)
        priceRange = try container.decodeIfPresent(String.self, forKey: .priceRange)
        favoriteMakers = try container.decodeIfPresent([String].self, forKey: .favoriteMakers) ?? []
        yearlyCollectTarget = try container.decodeIfPresent(String.self, forKey: .yearlyCollectTarget)
        collectorGoal = try container.decodeIfPresent(String.self, forKey: .collectorGoal)
        favoriteBrand = try container.decodeIfPresent(String.self, forKey: .favoriteBrand)
        collectionYears = try container.decodeIfPresent(String.self, forKey: .collectionYears)
        priceCheckFrequency = try container.decodeIfPresent(String.self, forKey: .priceCheckFrequency)
        watchIntent = try container.decodeIfPresent(WatchIntent.self, forKey: .watchIntent) ?? .own
        firstWatchID = try container.decodeIfPresent(String.self, forKey: .firstWatchID)
        firstWatchCostCents = try container.decodeIfPresent(Int.self, forKey: .firstWatchCostCents)
        firstWatchSaved = try container.decodeIfPresent(Bool.self, forKey: .firstWatchSaved) ?? false
        name = try container.decodeIfPresent(String.self, forKey: .name)
        hasAppleName = try container.decodeIfPresent(Bool.self, forKey: .hasAppleName) ?? false
        birthday = try container.decodeIfPresent(Birthday.self, forKey: .birthday)
        trackedPriceCount = try container.decodeIfPresent(Int.self, forKey: .trackedPriceCount)
        if favoriteBrand == nil {
            favoriteBrand = favoriteMakers.first
        }
        if favoriteMakers.isEmpty, let favoriteBrand {
            favoriteMakers = [favoriteBrand]
        }
    }

    static let empty = OnboardingAnswers()

    static let priceRanges: [(label: String, minCents: Int?, maxCents: Int?)] = [
        ("Under $1,000", nil, 100_000),
        ("$1,000 – $5,000", 100_000, 500_000),
        ("$5,000 – $15,000", 500_000, 1_500_000),
        ("$15,000+", 1_500_000, nil)
    ]
    /// A watch from the favorite brand, for artwork. The collector never said they own it.
    var favoriteSample: SampleWatchReference? {
        WatchmakerBrand.named(resolvedFavoriteBrand)?.renderedWatches.first
    }

    var goal: CollectorGoal? {
        collectorGoal.flatMap(CollectorGoal.init(rawValue:))
    }

    var resolvedFavoriteBrand: String? {
        favoriteBrand ?? favoriteMakers.first
    }

    mutating func selectFavoriteBrand(_ value: String) {
        favoriteBrand = value
        favoriteMakers = [value]
    }
}
