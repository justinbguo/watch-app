import XCTest
import SwiftUI
@testable import WatchApp

final class WatchInFrameTests: XCTestCase {
    func testFrameMorphKeepsItsBoundsAtIntermediateShapes() {
        let bounds = CGRect(x: 0, y: 0, width: 236, height: 236)
        for progress in [CGFloat(0), 0.25, 0.5, 0.75, 1] {
            let path = ScanReticleShape(roundness: progress).path(in: bounds)
            XCTAssertEqual(path.boundingRect, bounds)
        }
        XCTAssertEqual(ScanReticleShape.radius(in: bounds, roundness: 0.5), 70)
        XCTAssertEqual(ScanReticleShape.radius(in: bounds, roundness: 1), 118)
    }

    func testFrameShadeMorphsTheCutoutInsteadOfJumpingShapes() {
        let viewport = CGRect(x: 0, y: 0, width: 400, height: 800)
        let frame = CGRect(x: 82, y: 282, width: 236, height: 236)
        let nearCorner = CGPoint(x: frame.minX + 24, y: frame.minY + 24)
        let center = CGPoint(x: frame.midX, y: frame.midY)
        for progress in [CGFloat(0), 0.5, 0.75, 1] {
            let shade = ScanViewfinderShade(cutout: frame, roundness: progress).path(in: viewport)
            XCTAssertFalse(shade.cgPath.contains(center, using: .evenOdd))
            XCTAssertTrue(shade.cgPath.contains(CGPoint(x: 10, y: 10), using: .evenOdd))
            XCTAssertEqual(shade.cgPath.contains(nearCorner, using: .evenOdd), progress >= 0.75)
        }
    }

    func testASmallOrMissingBoxIsNotAWatch() {
        XCTAssertFalse(WatchInFrame.containsWatch(box: nil))
        XCTAssertFalse(WatchInFrame.containsWatch(box: CGRect(x: 0.4, y: 0.4, width: 0.05, height: 0.05)))
    }

    func testGuidanceUsesTheVisibleReticleInsteadOfTheWholeSensor() {
        let frame = ReticleFrame(preview: CGSize(width: 400, height: 800), reticle: CGRect(x: 100, y: 300, width: 200, height: 200))
        let image = CGSize(width: 3000, height: 4000)
        XCTAssertEqual(WatchInFrame.guidance(box: nil, image: image, frame: frame), .searching)
        XCTAssertEqual(WatchInFrame.guidance(box: CGRect(x: 0.49, y: 0.49, width: 0.02, height: 0.02), image: image, frame: frame), .moveCloser)
        XCTAssertEqual(WatchInFrame.guidance(box: CGRect(x: 0.1, y: 0.4, width: 0.2, height: 0.2), image: image, frame: frame), .center)
        XCTAssertEqual(WatchInFrame.guidance(box: CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2), image: image, frame: frame), .ready)
    }

    func testALargeEnoughBoxCountsAsAWatch() {
        XCTAssertTrue(WatchInFrame.containsWatch(box: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.4)))
    }
}
