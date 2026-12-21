import UIKit

/// Lightweight haptics for taps, selection, and confirmation.
/// No-ops during unit tests and UI tests so XCTest stays deterministic.
enum Haptics {
    /// Collector preference. Tests still force haptics off through `isEnabled`.
    static var userEnabled = true

    static func prepareSelection() {
        guard isEnabled else { return }
        selectionGenerator.prepare()
    }

    static func selection() {
        guard isEnabled else { return }
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
    }

    private static let selectionGenerator = UISelectionFeedbackGenerator()

    static func lightImpact() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func mediumImpact() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static var isEnabled: Bool {
        if LaunchConfiguration.isUITestMode { return false }
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return false }
        if NSClassFromString("XCTestCase") != nil { return false }
        return userEnabled
    }
}
