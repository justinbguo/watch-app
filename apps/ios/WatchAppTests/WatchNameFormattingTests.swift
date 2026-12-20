import XCTest
@testable import WatchApp

final class WatchNameFormattingTests: XCTestCase {
    func testDisplayModelStripsRepeatedBrandPrefix() {
        XCTAssertEqual(
            WatchNameFormatting.displayModel(brand: "Tudor", model: "Tudor Black Bay 58"),
            "Black Bay 58"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayModel(brand: "Rolex", model: "Rolex Submariner"),
            "Submariner"
        )
    }

    func testDisplayModelKeepsModelWhenBrandIsAlreadySeparate() {
        XCTAssertEqual(
            WatchNameFormatting.displayModel(brand: "Tudor", model: "Black Bay 58"),
            "Black Bay 58"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayModel(brand: "Grand Seiko", model: "Snowflake"),
            "Snowflake"
        )
    }

    func testDisplayModelIsCaseInsensitiveAndTrimsWhitespace() {
        XCTAssertEqual(
            WatchNameFormatting.displayModel(brand: "  tudor ", model: " TUDOR Black Bay 58 "),
            "Black Bay 58"
        )
    }

    func testDisplayModelFallsBackWhenFieldsAreMissing() {
        XCTAssertEqual(WatchNameFormatting.displayModel(brand: "Omega", model: nil), "Omega")
        XCTAssertEqual(WatchNameFormatting.displayModel(brand: nil, model: "Speedmaster"), "Speedmaster")
        XCTAssertEqual(WatchNameFormatting.displayModel(brand: "Tudor", model: "Tudor"), "Tudor")
        XCTAssertEqual(WatchNameFormatting.displayModel(brand: nil, model: nil), "Untitled watch")
    }
}
