import Foundation

/// Primary-to-rescue routing for a single paywall session.
enum PaywallFlow {
    enum DismissDestination: Equatable {
        case rescue
        case free
    }

    static func destinationAfterPrimaryClose(rescueOfferedThisSession: Bool) -> DismissDestination {
        rescueOfferedThisSession ? .free : .rescue
    }
}
