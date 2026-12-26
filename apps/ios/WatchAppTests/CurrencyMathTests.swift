import XCTest
@testable import WatchApp

final class CurrencyMathTests: XCTestCase {
    func testFormatsWholeDollarsFromCents() {
        XCTAssertEqual(CurrencyMath.formatUSD(cents: 1_085_000), "$10,850")
        XCTAssertEqual(CurrencyMath.formatUSD(cents: 0), "$0")
        XCTAssertEqual(CurrencyMath.formatUSD(cents: -250_000), "-$2,500")
    }

    func testFormatsRemainingCentsWithoutFloatingPoint() {
        XCTAssertEqual(CurrencyMath.formatUSD(cents: 199), "$1.99")
        XCTAssertEqual(CurrencyMath.formatUSD(cents: 5, includeCents: true), "$0.05")
    }

    func testGainLossAndPercentUseIntegerMath() {
        XCTAssertEqual(CurrencyMath.gainLossCents(valueCents: 1_085_000, costCents: 980_000), 105_000)
        XCTAssertEqual(CurrencyMath.formatSignedUSD(cents: 105_000), "+$1,050")
        XCTAssertEqual(
            CurrencyMath.gainLossTenthsOfPercent(valueCents: 11_000, costCents: 10_000),
            100
        )
        XCTAssertEqual(CurrencyMath.formatPercent(tenthsOfPercent: 100), "+10.0%")
        XCTAssertEqual(CurrencyMath.formatPercent(tenthsOfPercent: -25), "-2.5%")
        XCTAssertNil(CurrencyMath.gainLossTenthsOfPercent(valueCents: 100, costCents: 0))
    }

    func testParsesDollarStringsIntoCents() {
        XCTAssertEqual(CurrencyMath.cents(fromDollarString: "10850"), 1_085_000)
        XCTAssertEqual(CurrencyMath.cents(fromDollarString: "$1,085.50"), 108_550)
        XCTAssertEqual(CurrencyMath.cents(fromDollarString: "12.5"), 1_250)
        XCTAssertNil(CurrencyMath.cents(fromDollarString: "abc"))
        XCTAssertEqual(CurrencyMath.groupedInput("10,85"), "1,085")
        XCTAssertEqual(CurrencyMath.groupedInput("$1085.505"), "1,085.50")
        XCTAssertEqual(CurrencyMath.groupedInput("12."), "12.")
        XCTAssertEqual(CurrencyMath.groupedInput(""), "")
    }
}
