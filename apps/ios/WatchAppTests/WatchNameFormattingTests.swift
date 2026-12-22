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

    func testDisplayBrandKeepsOmegaOnTheSpeedmasterRow() {
        XCTAssertEqual(
            WatchNameFormatting.displayBrand(brand: "Omega", model: "Speedmaster Professional"),
            "Omega"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayBrand(brand: nil, model: "Speedmaster Professional"),
            "Omega"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayBrand(brand: "  ", model: "Omega Speedmaster Professional"),
            "Omega"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayModel(brand: nil, model: "Speedmaster Professional"),
            "Speedmaster Professional"
        )
    }

    func testDisplayTitleJoinsBrandAndModelOnOneLine() {
        XCTAssertEqual(
            WatchNameFormatting.displayTitle(brand: "Rolex", model: "Submariner"),
            "Rolex Submariner"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayTitle(brand: "Omega", model: "Speedmaster Professional"),
            "Omega Speedmaster Professional"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayTitle(brand: "Tudor", model: "Tudor Black Bay 58"),
            "Tudor Black Bay 58"
        )
        XCTAssertEqual(
            WatchNameFormatting.displayTitle(brand: nil, model: nil),
            "Untitled watch"
        )
    }

    func testDiscoveryCardTitleOmitsBrandOnlyOnBrandTabs() {
        XCTAssertEqual(
            WatchNameFormatting.discoveryCardTitle(brand: "Grand Seiko", model: "Snowflake", omitBrand: false),
            "Grand Seiko Snowflake"
        )
        XCTAssertEqual(
            WatchNameFormatting.discoveryCardTitle(brand: "Grand Seiko", model: "Snowflake", omitBrand: true),
            "Snowflake"
        )
        XCTAssertEqual(
            WatchNameFormatting.discoveryCardTitle(brand: "Rolex", model: "Submariner", omitBrand: true),
            "Submariner"
        )
    }
}
