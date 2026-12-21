import UIKit
import XCTest
@testable import WatchApp

final class TypographyTrackingTests: XCTestCase {
    func testTrackingTokensStayTightAndEditorial() {
        XCTAssertEqual(AppTheme.Tracking.hero, -1.1, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.title, -0.6, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.numeric, -0.4, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.headline, -0.3, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.tight, -0.2, accuracy: 0.001)
        XCTAssertLessThan(AppTheme.Tracking.hero, AppTheme.Tracking.title)
        XCTAssertLessThan(AppTheme.Tracking.title, AppTheme.Tracking.numeric)
        XCTAssertLessThan(AppTheme.Tracking.numeric, AppTheme.Tracking.headline)
        XCTAssertLessThan(AppTheme.Tracking.headline, 0)
        XCTAssertGreaterThanOrEqual(AppTheme.Tracking.title, -0.8)
        XCTAssertLessThanOrEqual(AppTheme.Tracking.title, -0.5)
    }

    func testTabBarClearanceLeavesRoomAboveTheFloatingBar() {
        XCTAssertGreaterThanOrEqual(AppTheme.Layout.tabBarClearance, 160)
        XCTAssertGreaterThan(AppTheme.Layout.tabBarClearance, AppTheme.Layout.tabBarHeight)
    }

    func testPass4LayoutTokensStayCompactAndUniform() {
        XCTAssertEqual(AppTheme.Layout.filterPillHeight, 28)
        XCTAssertEqual(AppTheme.Layout.watchRowArtwork, 52)
        XCTAssertEqual(AppTheme.Layout.watchRowVerticalPadding, 12)
        XCTAssertEqual(AppTheme.Layout.bottomDockButton, 44)
    }

    func testMonoFontNamesMatchBundledJetBrainsCuts() {
        XCTAssertEqual(AppTheme.Typography.jetBrainsMonoMediumName, "JetBrainsMono-Medium")
        XCTAssertEqual(AppTheme.Typography.jetBrainsMonoBoldName, "JetBrainsMono-Bold")
        XCTAssertTrue(AppTheme.Typography.isCustomMonoAvailable(weight: .medium))
        XCTAssertTrue(AppTheme.Typography.isCustomMonoAvailable(weight: .bold))
        XCTAssertNotNil(UIFont(name: "JetBrainsMono-Medium", size: 16))
        XCTAssertNotNil(UIFont(name: "JetBrainsMono-Bold", size: 16))
    }

    func testMonoHelperReturnsAFontForEveryWeight() {
        for weight: AppTheme.Typography.Weight in [.regular, .medium, .semibold, .bold] {
            let font = AppTheme.Typography.mono(size: 18, weight: weight)
            XCTAssertNotNil(font)
        }
        XCTAssertNotNil(AppTheme.Typography.moneyLarge)
        XCTAssertNotNil(AppTheme.Typography.moneyCaption)
    }

    func testBundledFontFilesAndLicenseShipWithTheAppTarget() throws {
        let fonts = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("WatchApp/Resources/Fonts")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("JetBrainsMono-Medium.ttf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("JetBrainsMono-Bold.ttf").path))
        let license = try String(contentsOf: fonts.appendingPathComponent("OFL.txt"), encoding: .utf8)
        XCTAssertTrue(license.contains("SIL OPEN FONT LICENSE"))
        XCTAssertTrue(license.contains("JetBrains Mono"))
    }
}
