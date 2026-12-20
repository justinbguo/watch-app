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

    static var identificationDelayNanoseconds: UInt64 {
        isUITestMode ? 250_000_000 : 1_600_000_000
    }
}
