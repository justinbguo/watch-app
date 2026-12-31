import XCTest
@testable import WatchApp

final class WatchInFrameTests: XCTestCase {
    func testASmallOrMissingBoxIsNotAWatch() {
        XCTAssertFalse(WatchInFrame.containsWatch(box: nil))
        XCTAssertFalse(WatchInFrame.containsWatch(box: CGRect(x: 0.4, y: 0.4, width: 0.05, height: 0.05)))
    }

    func testALargeEnoughBoxCountsAsAWatch() {
        XCTAssertTrue(WatchInFrame.containsWatch(box: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.4)))
    }
}
