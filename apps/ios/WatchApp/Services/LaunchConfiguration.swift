import Foundation

enum LaunchConfiguration {
    static var arguments: [String] {
        ProcessInfo.processInfo.arguments
    }

    static var isUITestMode: Bool {
        arguments.contains("-UITestMode")
    }

    static var skipOnboarding: Bool {
        arguments.contains("-UITestSkipOnboarding")
    }

    /// `-UITestCollectionCount N` seeds N sample watches. Honored only with
    /// `-UITestMode`, which resets the store on launch.
    static var collectionCount: Int? {
        collectionCount(in: arguments)
    }

    static func collectionCount(in arguments: [String]) -> Int? {
        guard arguments.contains("-UITestMode"),
              let flag = arguments.firstIndex(of: "-UITestCollectionCount"),
              arguments.indices.contains(flag + 1),
              let count = Int(arguments[flag + 1]),
              count > 0 else { return nil }
        return count
    }

    /// `-UITestDemoCollection` opens the sample collection. Honored only with `-UITestMode`.
    static var seedsDemoCollection: Bool {
        isUITestMode && arguments.contains("-UITestDemoCollection")
    }

    /// UI tests skip the first-run tour unless they pass `-UITestTour`.
    static var showsTour: Bool {
        !isUITestMode || arguments.contains("-UITestTour")
    }

    /// `-UITestFreePlan` keeps seeded watches on the Free plan, so 3 of them reach the cap.
    static var seedsFreePlan: Bool {
        arguments.contains("-UITestFreePlan")
    }

    /// Cold-start overlay hold. UI tests skip the splash so journeys stay deterministic.
    static var splashHoldNanoseconds: UInt64 {
        isUITestMode ? 0 : 600_000_000
    }

    static var identificationDelayNanoseconds: UInt64 {
        isUITestMode ? 250_000_000 : 1_600_000_000
    }

    /// Three identifying checklist rows. Normal runs land near 2.4s.
    /// `-UITestMode` stays short and still leaves a Continue fallback on screen.
    static var scanIdentifyingStageDelayNanoseconds: UInt64 {
        isUITestMode ? 160_000_000 : 720_000_000
    }

    /// How long the onboarding scan rests on its match.
    static var scanMatchHoldNanoseconds: UInt64 {
        isUITestMode ? 120_000_000 : 800_000_000
    }

    static var scanIdentifyingHoldNanoseconds: UInt64 {
        isUITestMode ? 120_000_000 : 240_000_000
    }

    static var scanIdentifyingDurationNanoseconds: UInt64 {
        (scanIdentifyingStageDelayNanoseconds * 3) + scanIdentifyingHoldNanoseconds
    }
}
