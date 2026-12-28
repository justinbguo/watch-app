import XCTest
@testable import WatchApp

final class FeedMediaTests: XCTestCase {
    func testDetectsAllowedImageTypesAndRejectsHTML() {
        XCTAssertEqual(FeedMedia.detectContentType(Data([0xff, 0xd8, 0xff, 0xe0] + Array(repeating: 0, count: 8))), "image/jpeg")
        XCTAssertEqual(
            FeedMedia.detectContentType(Data([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0])),
            "image/png"
        )
        XCTAssertEqual(
            FeedMedia.detectContentType(Data([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50])),
            "image/webp"
        )
        XCTAssertEqual(
            FeedMedia.detectContentType(Data([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63])),
            "image/heic"
        )
        XCTAssertNil(FeedMedia.detectContentType(Data("<html>nope</html>".utf8)))
    }

    func testPrepareRejectsUnsupportedAndOversizedPayloads() {
        XCTAssertThrowsError(try FeedMedia.prepareForUpload(Data("<html>bad</html>".utf8))) { error in
            XCTAssertEqual(error as? FeedMediaError, .unsupportedType)
        }
        var huge = Data([0xff, 0xd8, 0xff, 0xe0])
        huge.append(Data(repeating: 0, count: FeedMedia.maxBytes))
        XCTAssertThrowsError(try FeedMedia.prepareForUpload(huge)) { error in
            XCTAssertEqual(error as? FeedMediaError, .tooLarge)
        }
    }

    func testPrepareCompressesAJPEGUnderTheBucketCap() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2_400, height: 1_800)).image { context in
            UIColor.darkGray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2_400, height: 1_800))
        }
        let original = try XCTUnwrap(image.jpegData(compressionQuality: 1))
        let prepared = try FeedMedia.prepareForUpload(original)
        XCTAssertEqual(prepared.contentType, "image/jpeg")
        XCTAssertLessThanOrEqual(prepared.byteSize, FeedMedia.maxBytes)
        XCTAssertEqual(FeedMedia.detectContentType(prepared.data), "image/jpeg")
        let decoded = try XCTUnwrap(UIImage(data: prepared.data))
        XCTAssertLessThanOrEqual(max(decoded.size.width, decoded.size.height), FeedMedia.maxPixel + 1)
    }

    func testLocalFileNameFlattensStoragePaths() {
        XCTAssertEqual(FeedMedia.localFileName(for: "user/shot.jpg"), "user_shot.jpg")
        XCTAssertEqual(FeedMedia.localFileName(for: "shot.jpg"), "shot.jpg")
    }
}
