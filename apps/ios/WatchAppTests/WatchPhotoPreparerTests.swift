import UIKit
import XCTest
@testable import WatchApp

final class WatchPhotoPreparerTests: XCTestCase {
    func testDialNamesSurviveABezelFullOfNumbers() {
        let bezel = (1...20).map(String.init)
        let kept = WatchPhotoPreparer.keptLines(bezel + ["MONACO"])
        XCTAssertEqual(kept.first, "MONACO")
        XCTAssertEqual(kept.count, PhotoCheckLimits.maxTextLines)
    }

    func testReticleCropUndoesTheScalingOfATallPreview() {
        // A 3000 x 4000 photo fills a 400 x 800 preview at 0.2, which hides 100 pt on each side.
        let frame = ReticleFrame(
            preview: CGSize(width: 400, height: 800),
            reticle: CGRect(x: 100, y: 300, width: 200, height: 200)
        )
        let crop = WatchPhotoPreparer.cropRect(image: CGSize(width: 3000, height: 4000), frame: frame)
        // 40 pt of margin on each side of the reticle.
        XCTAssertEqual(crop, CGRect(x: 800, y: 1300, width: 1400, height: 1400))
    }

    func testReticleCropUndoesTheScalingOfAWidePreview() {
        // A 1000 x 1000 photo fills an 800 x 400 preview at 0.8, which hides 200 pt above and below.
        let frame = ReticleFrame(
            preview: CGSize(width: 800, height: 400),
            reticle: CGRect(x: 300, y: 100, width: 200, height: 200)
        )
        let crop = WatchPhotoPreparer.cropRect(image: CGSize(width: 1000, height: 1000), frame: frame)
        XCTAssertEqual(crop, CGRect(x: 325, y: 325, width: 350, height: 350))
    }

    func testCropStaysInsideThePhotoAndIgnoresAnUnmeasuredPreview() {
        let image = CGSize(width: 300, height: 400)
        let edge = ReticleFrame(preview: image, reticle: CGRect(x: -50, y: 350, width: 200, height: 200))
        XCTAssertTrue(CGRect(origin: .zero, size: image).contains(WatchPhotoPreparer.cropRect(image: image, frame: edge)))
        let unmeasured = ReticleFrame(preview: .zero, reticle: .zero)
        XCTAssertEqual(
            WatchPhotoPreparer.cropRect(image: image, frame: unmeasured), CGRect(origin: .zero, size: image)
        )
    }

    func testLibraryCropFlipsTheVisionBoxAndPadsIt() {
        let crop = WatchPhotoPreparer.cropRect(
            image: CGSize(width: 1000, height: 1000), subject: CGRect(x: 0.25, y: 0.5, width: 0.25, height: 0.25)
        )
        XCTAssertEqual(crop, CGRect(x: 220, y: 220, width: 310, height: 310))
    }

    func testLibraryPhotoIsKeptWholeWithoutABelievableSubject() {
        let image = CGSize(width: 1000, height: 1000)
        let whole = CGRect(origin: .zero, size: image)
        XCTAssertEqual(WatchPhotoPreparer.cropRect(image: image, subject: nil), whole)
        XCTAssertEqual(
            WatchPhotoPreparer.cropRect(image: image, subject: CGRect(x: 0.4, y: 0.4, width: 0.05, height: 0.05)), whole
        )
    }

    func testCheckTellsSharpBlurredAndBlownOutApart() {
        let size = 80
        let checks = pixels(size) { x, y in (x / 4 + y / 4) % 2 == 0 ? 40 : 200 }
        XCTAssertNil(WatchPhotoPreparer.problem(in: checks))
        XCTAssertEqual(WatchPhotoPreparer.problem(in: pixels(size) { x, _ in UInt8(60 + x) }), .blur)
        let spot = pixels(size) { x, y in
            (30..<55).contains(x) && (30..<55).contains(y) ? 255 : (x / 4 + y / 4) % 2 == 0 ? 40 : 200
        }
        XCTAssertEqual(WatchPhotoPreparer.problem(in: spot), .glare)
        let brightWall = pixels(size) { x, y in y < 18 ? 255 : (x / 4 + y / 4) % 2 == 0 ? 40 : 200 }
        XCTAssertNil(WatchPhotoPreparer.problem(in: brightWall), "Only the middle of the photo can hide a dial")
    }

    func testPrepareTurnsTheRotationTagIntoPixelsBeforeItCrops() async throws {
        // Stored on its side: red on the left ends up on top once the tag is applied.
        let stored = draw(CGSize(width: 800, height: 600)) { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 600))
        }
        let tagged = UIImage(cgImage: try XCTUnwrap(stored.cgImage), scale: 1, orientation: .right)
        let data = try XCTUnwrap(tagged.jpegData(compressionQuality: 1))
        let top = ReticleFrame(
            preview: CGSize(width: 600, height: 800), reticle: CGRect(x: 200, y: 100, width: 200, height: 200)
        )
        let result = await WatchPhotoPreparer.prepare(data, reticle: top)
        let prepared = try XCTUnwrap(result)
        let image = try XCTUnwrap(UIImage(data: prepared.jpeg))
        XCTAssertEqual(image.imageOrientation, .up)
        XCTAssertEqual(image.size, CGSize(width: 280, height: 280))
        let color = try centerColor(image)
        XCTAssertGreaterThan(color.red, 200)
        XCTAssertLessThan(color.blue, 60)
        XCTAssertEqual(prepared.source, .camera)
    }

    func testPrepareReadsDialText() async throws {
        let photo = draw(CGSize(width: 900, height: 900)) { context in
            UIColor.darkGray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 900, height: 900))
            ("TUDOR" as NSString).draw(
                at: CGPoint(x: 230, y: 390),
                withAttributes: [.font: UIFont.boldSystemFont(ofSize: 120), .foregroundColor: UIColor.white]
            )
        }
        let data = try XCTUnwrap(photo.jpegData(compressionQuality: 0.95))
        let whole = ReticleFrame(
            preview: CGSize(width: 900, height: 900), reticle: CGRect(x: 0, y: 0, width: 900, height: 900)
        )
        let prepared = await WatchPhotoPreparer.prepare(data, reticle: whole)
        XCTAssertEqual(prepared?.dialText, ["TUDOR"])
    }

    func testPrepareRejectsDataThatIsNotAPhoto() async {
        let prepared = await WatchPhotoPreparer.prepare(Data("not a photo".utf8), reticle: nil)
        XCTAssertNil(prepared)
    }

    func testScanUploadUsesTheSmallerDefault() {
        XCTAssertEqual(PhotoCheckLimits.longestSide, 1024)
        XCTAssertEqual(PhotoCheckLimits.jpegQuality, 0.78)
    }

    // MARK: Helpers

    private func pixels(_ size: Int, _ value: (Int, Int) -> UInt8) -> WatchPhotoPreparer.GrayPixels {
        let values = (0..<size * size).map { value($0 % size, $0 / size) }
        return WatchPhotoPreparer.GrayPixels(width: size, height: size, values: values)
    }

    private func draw(_ size: CGSize, _ actions: (UIGraphicsImageRendererContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image(actions: actions)
    }

    private func centerColor(_ image: UIImage) throws -> (red: UInt8, blue: UInt8) {
        let cgImage = try XCTUnwrap(image.cgImage)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (pixel[0], pixel[2])
    }
}
