import Foundation

/// Integer-cent money helpers. All currency math stays in `Int` cents.
enum CurrencyMath {
    static let usd = "USD"

    static func formatUSD(cents: Int, includeCents: Bool = false) -> String {
        let negative = cents < 0
        let absolute = abs(cents)
        let dollars = absolute / 100
        let remainder = absolute % 100
        let grouped = groupedDollars(dollars)
        let showFraction = includeCents || remainder != 0
        let body = showFraction
            ? "$\(grouped).\(String(format: "%02d", remainder))"
            : "$\(grouped)"
        return negative ? "-\(body)" : body
    }

    static func formatSignedUSD(cents: Int) -> String {
        if cents > 0 {
            return "+\(formatUSD(cents: cents))"
        }
        return formatUSD(cents: cents)
    }

    static func gainLossCents(valueCents: Int, costCents: Int) -> Int {
        valueCents - costCents
    }

    /// Percent change in tenths of a percent, using integer math only.
    /// Example: value 11000, cost 10000 -> 100 (10.0%).
    static func gainLossTenthsOfPercent(valueCents: Int, costCents: Int) -> Int? {
        guard costCents != 0 else { return nil }
        let gain = gainLossCents(valueCents: valueCents, costCents: costCents)
        return (gain * 1_000) / costCents
    }

    static func formatPercent(tenthsOfPercent: Int) -> String {
        let negative = tenthsOfPercent < 0
        let absolute = abs(tenthsOfPercent)
        let whole = absolute / 10
        let tenth = absolute % 10
        let body = "\(whole).\(tenth)%"
        if tenthsOfPercent > 0 { return "+\(body)" }
        if negative { return "-\(body)" }
        return body
    }

    static func cents(fromDollarString raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
        guard !trimmed.isEmpty else { return nil }
        let negative = trimmed.hasPrefix("-")
        let unsigned = negative ? String(trimmed.dropFirst()) : trimmed
        let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, let dollars = Int(parts[0].isEmpty ? "0" : parts[0]) else {
            return nil
        }
        var cents = 0
        if parts.count == 2 {
            let fraction = String(parts[1])
            guard fraction.count <= 2, fraction.allSatisfy(\.isNumber) else { return nil }
            let padded = fraction.padding(toLength: 2, withPad: "0", startingAt: 0)
            guard let parsed = Int(padded) else { return nil }
            cents = parsed
        }
        let total = dollars * 100 + cents
        return negative ? -total : total
    }

    /// Editable text for a price field. Round-trips through `cents(fromDollarString:)`.
    static func fieldText(cents: Int) -> String {
        cents % 100 == 0 ? String(cents / 100) : String(format: "%d.%02d", cents / 100, cents % 100)
    }

    static func dollarsDecimal(fromCents cents: Int) -> Decimal {
        Decimal(cents) / 100
    }

    static func cents(fromDollars dollars: Decimal) -> Int {
        var value = dollars * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    /// Adds thousands separators to a typed amount, and drops anything that is not a dollar amount.
    static func groupedInput(_ raw: String) -> String {
        let allowed = raw.filter { $0.isASCII && ($0.isNumber || $0 == ".") }
        let parts = allowed.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard let whole = parts.first else { return "" }
        let dollars = Int(whole.prefix(9)).map(groupedDollars) ?? ""
        guard parts.count == 2 else { return dollars }
        return "\(dollars.isEmpty ? "0" : dollars).\(parts[1].filter(\.isNumber).prefix(2))"
    }

    private static let dollarsFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        return formatter
    }()

    private static func groupedDollars(_ dollars: Int) -> String {
        dollarsFormatter.string(from: NSNumber(value: dollars)) ?? "\(dollars)"
    }
}

enum CurrencyFormat {
    static func usd(_ cents: Int) -> String {
        CurrencyMath.formatUSD(cents: cents)
    }

    static func usd(_ value: Decimal) -> String {
        CurrencyMath.formatUSD(cents: CurrencyMath.cents(fromDollars: value))
    }
}
