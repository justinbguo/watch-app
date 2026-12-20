import Foundation

struct OnboardingState: Codable, Hashable {
    var completed: Bool
    var currentStep: Step
    var watchCountAnswer: String?
    var priceRangeAnswer: String?
    var favoriteMakers: [String]
    var notificationPromptShown: Bool
    var usedDemoCollection: Bool

    enum Step: String, Codable, Hashable {
        case hook
        case watchCount
        case priceRange
        case makers
        case addWatch
        case building
        case aha
        case paywall
        case done
    }

    static let fresh = OnboardingState(
        completed: false,
        currentStep: .hook,
        watchCountAnswer: nil,
        priceRangeAnswer: nil,
        favoriteMakers: [],
        notificationPromptShown: false,
        usedDemoCollection: false
    )
}

struct OnboardingAnswers {
    static let watchCounts = ["None yet", "1", "2–5", "6–10", "More than 10"]
    static let priceRanges: [(label: String, minCents: Int?, maxCents: Int?)] = [
        ("Under $1,000", nil, 100_000),
        ("$1,000 – $5,000", 100_000, 500_000),
        ("$5,000 – $15,000", 500_000, 1_500_000),
        ("$15,000+", 1_500_000, nil)
    ]
    static let makers = ["Rolex", "Omega", "Tudor", "Cartier", "Grand Seiko", "Seiko", "Other"]
}
