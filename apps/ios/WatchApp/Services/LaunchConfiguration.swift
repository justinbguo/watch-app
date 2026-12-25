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

    /// Four personalizing stages plus a short hold. Normal runs land near 3.8s.
    /// `-UITestMode` stays visible for about 1.6 s so XCTest can observe the title.
    static var personalizingStageDelayNanoseconds: UInt64 {
        isUITestMode ? 320_000_000 : 850_000_000
    }

    static var personalizingHoldNanoseconds: UInt64 {
        isUITestMode ? 320_000_000 : 400_000_000
    }

    static var personalizingDurationNanoseconds: UInt64 {
        (personalizingStageDelayNanoseconds * 4) + personalizingHoldNanoseconds
    }

    /// Three identifying checklist rows. Normal runs land near 2.4s.
    /// `-UITestMode` stays short and still leaves a Continue fallback on screen.
    static var scanIdentifyingStageDelayNanoseconds: UInt64 {
        isUITestMode ? 160_000_000 : 720_000_000
    }

    static var scanIdentifyingHoldNanoseconds: UInt64 {
        isUITestMode ? 120_000_000 : 240_000_000
    }

    static var scanIdentifyingDurationNanoseconds: UInt64 {
        (scanIdentifyingStageDelayNanoseconds * 3) + scanIdentifyingHoldNanoseconds
    }
}
