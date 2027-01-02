import Foundation

enum LaunchConfiguration {
    static var arguments: [String] {
        ProcessInfo.processInfo.arguments
    }

    static var isUITestMode: Bool {
        arguments.contains("-UITestMode")
    }

    /// UI tests shorten the scan animations unless they pass `-UITestRealTime` to measure them.
    static var shortensScan: Bool {
        isUITestMode && !arguments.contains("-UITestRealTime")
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

    /// `-UITestServerWatches` lists sample server models. Honored only with `-UITestMode`.
    static var listsServerWatches: Bool {
        isUITestMode && arguments.contains("-UITestServerWatches")
    }

    /// UI tests skip the first-run tour unless they pass `-UITestTour`.
    static var showsTour: Bool {
        !isUITestMode || arguments.contains("-UITestTour")
    }

    /// `-UITestFreePlan` keeps seeded watches on the Free plan, so 10 of them reach the cap.
    static var seedsFreePlan: Bool {
        arguments.contains("-UITestFreePlan")
    }

    /// `-UITestMessagingSendFails` makes the mock inbox mark the next sends as failed.
    /// Honored only with `-UITestMode`.
    static var messagingSendFails: Bool {
        isUITestMode && arguments.contains("-UITestMessagingSendFails")
    }

    /// Holds the stub purchase long enough to verify accessible busy buttons. Never affects StoreKit.
    static var delaysTestPurchase: Bool {
        isUITestMode && arguments.contains("-UITestPurchaseDelay")
    }

    /// Cold-start overlay hold. UI tests skip the splash so journeys stay deterministic.
    static var splashHoldNanoseconds: UInt64 {
        isUITestMode ? 0 : 600_000_000
    }

    static var identificationDelayNanoseconds: UInt64 {
        isUITestMode ? 250_000_000 : 1_600_000_000
    }

    /// Timing for the illustrative onboarding scan only; real scans follow the server response.
    static var scanIdentifyingStageDelayNanoseconds: UInt64 {
        shortensScan ? 160_000_000 : 720_000_000
    }

    static var scanMatchHoldNanoseconds: UInt64 {
        shortensScan ? 120_000_000 : 800_000_000
    }

    /// The shortest a scan page shows before it can land.
    static var scanMinimumSeconds: Double { shortensScan ? 0.3 : 1.6 }

    /// Gap between labels on the result reveal.
    static var scanRevealBeatNanoseconds: UInt64 {
        shortensScan ? 60_000_000 : 450_000_000
    }
}
