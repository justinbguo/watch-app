import Foundation

/// Exact base-10 conversion between Swift integer cents and Postgres `numeric(12, 2)` dollars.
/// Avoids binary floating-point rounding drift at the PostgREST boundary.
enum MoneyConverter {
    private static let roundingBehavior = NSDecimalNumberHandler(
        roundingMode: .plain,
        scale: 0,
        raiseOnExactness: false,
        raiseOnOverflow: false,
        raiseOnUnderflow: false,
        raiseOnDivideByZero: false
    )

    static func centsToDollars(_ cents: Int) -> Decimal {
        Decimal(cents) / Decimal(100)
    }

    static func centsToDollarString(_ cents: Int) -> String {
        let sign = cents < 0 ? "-" : ""
        let absCents = abs(cents)
        let whole = absCents / 100
        let fraction = absCents % 100
        return "\(sign)\(whole).\(String(format: "%02d", fraction))"
    }

    static func dollarsToCents(_ dollars: Decimal) -> Int {
        let scaled = (dollars as NSDecimalNumber)
            .multiplying(by: NSDecimalNumber(value: 100))
            .rounding(accordingToBehavior: roundingBehavior)
        return Int(scaled.int64Value)
    }

    static func dollarStringToCents(_ dollarString: String) -> Int? {
        let trimmed = dollarString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let decimal = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")),
              !decimal.isNaN else {
            return nil
        }
        return dollarsToCents(decimal)
    }
}
