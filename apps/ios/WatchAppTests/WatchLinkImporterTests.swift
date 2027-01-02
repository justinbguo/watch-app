import XCTest
@testable import WatchApp

final class WatchLinkImporterTests: XCTestCase {
    func testNormalizeAddsHTTPSAndRejectsInvalidLinks() {
        XCTAssertEqual(
            WatchLinkImporter.normalize("chrono24.com/rolex/submariner-124060.htm")?.absoluteString,
            "https://chrono24.com/rolex/submariner-124060.htm"
        )
        XCTAssertEqual(
            WatchLinkImporter.normalize("  https://example.com/watch.jpg  ")?.absoluteString,
            "https://example.com/watch.jpg"
        )
        XCTAssertNil(WatchLinkImporter.normalize(""))
        XCTAssertNil(WatchLinkImporter.normalize("not a link"))
        XCTAssertNil(WatchLinkImporter.normalize("ftp://example.com/watch.jpg"))
    }

    func testCatalogMatchFindsReferenceInURL() {
        let match = WatchLinkImporter.catalogMatch(from: "https://www.chrono24.com/rolex/submariner-124060--id12345.htm")
        XCTAssertEqual(match?.referenceNumber, "124060")
    }

    func testCatalogMatchFindsBrandAndModelInTitle() {
        let match = WatchLinkImporter.catalogMatch(from: "Tudor Black Bay 58 Steel Automatic Watch")
        XCTAssertEqual(match?.brand, "Tudor")
        XCTAssertEqual(match?.model, "Black Bay 58")
    }

    func testExtractImageURLAndTitleFromHTML() {
        let html = """
        <html><head>
        <title>Rolex Submariner 124060 | Chrono24</title>
        <meta property="og:image" content="/images/submariner.jpg" />
        </head><body></body></html>
        """
        let base = URL(string: "https://www.chrono24.com/rolex/submariner")!
        XCTAssertEqual(
            WatchLinkImporter.extractImageURL(from: html, baseURL: base)?.absoluteString,
            "https://www.chrono24.com/images/submariner.jpg"
        )
        XCTAssertEqual(WatchLinkImporter.extractTitle(from: html), "Rolex Submariner 124060 | Chrono24")
    }

    func testAddWatchFlowStartsAtFullScreenCamera() {
        XCTAssertEqual(AddWatchFlow.initialStage, .camera)
        XCTAssertEqual(AddWatchFlow.popupStyle(for: .url), .tray)
        XCTAssertEqual(AddWatchFlow.popupStyle(for: .search), .fullCard)
        XCTAssertEqual(AddWatchFlow.popupStyle(for: .camera), .fullScreen)
        XCTAssertFalse(AddWatchFlow.usesFullScreenChrome(for: .url))
        XCTAssertTrue(AddWatchFlow.usesFullScreenChrome(for: .camera))
    }
}
