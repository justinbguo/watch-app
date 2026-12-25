import SwiftUI
import XCTest
@testable import WatchApp

final class CollectionViewModeTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUpWithError() throws {
        suiteName = "WatchApp.CollectionViewMode.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
    }

    func testCollectionViewModeCyclesThroughListTwoColumnAndThreeColumn() {
        XCTAssertEqual(CollectionViewMode.list.next, .twoColumn)
        XCTAssertEqual(CollectionViewMode.twoColumn.next, .threeColumn)
        XCTAssertEqual(CollectionViewMode.threeColumn.next, .list)
        XCTAssertEqual(CollectionViewMode.list.next.next.next, .list)
        XCTAssertEqual(CollectionViewMode.allCases, [.list, .twoColumn, .threeColumn])
        XCTAssertEqual(CollectionViewMode.twoColumn.columnCount, 2)
        XCTAssertEqual(CollectionViewMode.threeColumn.columnCount, 3)
        XCTAssertNil(CollectionViewMode.list.columnCount)
    }

    func testCollectionViewModeSwitcherAnnouncesCurrentAndNextMode() {
        XCTAssertEqual(CollectionViewMode.switcherAccessibilityIdentifier, "collection-view-switcher")
        XCTAssertEqual(CollectionViewMode.list.accessibilityLabel, "List")
        XCTAssertEqual(CollectionViewMode.twoColumn.accessibilityLabel, "Two column cards")
        XCTAssertEqual(CollectionViewMode.threeColumn.accessibilityLabel, "Three column cards")
        XCTAssertEqual(CollectionViewMode.list.cycleAccessibilityHint, "Shows Two column cards")
        XCTAssertEqual(CollectionViewMode.twoColumn.cycleAccessibilityHint, "Shows Three column cards")
        XCTAssertEqual(CollectionViewMode.threeColumn.cycleAccessibilityHint, "Shows List")
        XCTAssertEqual(CollectionViewMode.list.systemImage, "list.bullet")
        XCTAssertEqual(CollectionViewMode.twoColumn.systemImage, "square.grid.2x2")
        XCTAssertEqual(CollectionViewMode.threeColumn.systemImage, "square.grid.3x3")
        XCTAssertEqual(CollectionSort.recentlyAdded.rawValue, "Recently Added")
        XCTAssertEqual(CollectionSort.recentlyAdded.title, "Recent")
        XCTAssertEqual(CollectionSort.gainLoss.rawValue, "Gain/Loss")
        XCTAssertEqual(CollectionSort.value.rawValue, "Value")
    }

    func testCollectionViewModePersistsAndRestoresFromDefaults() {
        XCTAssertEqual(CollectionViewMode.load(from: defaults), .list)

        CollectionViewMode.persist(.threeColumn, to: defaults)
        XCTAssertEqual(defaults.string(forKey: CollectionViewMode.storageKey), "threeColumn")
        XCTAssertEqual(CollectionViewMode.load(from: defaults), .threeColumn)

        CollectionViewMode.persist(.twoColumn, to: defaults)
        XCTAssertEqual(CollectionViewMode.load(from: defaults), .twoColumn)

        CollectionViewMode.persist(.list, to: defaults)
        XCTAssertEqual(CollectionViewMode.load(from: defaults), .list)
    }

    func testUnknownCollectionViewModeFallsBackToList() {
        XCTAssertEqual(CollectionViewMode.resolved(from: nil), .list)
        XCTAssertEqual(CollectionViewMode.resolved(from: "mosaic"), .list)
        XCTAssertEqual(CollectionViewMode.default, .list)
        defaults.set("not-a-mode", forKey: CollectionViewMode.storageKey)
        XCTAssertEqual(CollectionViewMode.load(from: defaults), .list)
    }

    func testRotatingEmojiRunsOnlyWhileTheCollectorCanSeeIt() {
        XCTAssertTrue(RotatingEmoji.rotates(reduceMotion: false, isTabActive: true, isCovered: false))
        XCTAssertFalse(RotatingEmoji.rotates(reduceMotion: false, isTabActive: false, isCovered: false), "Another tab is showing")
        XCTAssertFalse(RotatingEmoji.rotates(reduceMotion: false, isTabActive: true, isCovered: true), "A pop-up covers the card")
        XCTAssertFalse(RotatingEmoji.rotates(reduceMotion: true, isTabActive: true, isCovered: false), "Reduce Motion holds the first emoji")
    }

    func testRotatingEmojiRunsByDefaultOutsideTheTabShell() {
        XCTAssertTrue(EnvironmentValues().isTabActive)
        XCTAssertFalse(RotatingEmoji().isCovered)
    }
}
