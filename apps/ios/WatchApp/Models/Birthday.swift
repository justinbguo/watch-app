import Foundation

/// A calendar day with no time zone, so travel never moves someone's birth year.
struct Birthday: Codable, Hashable {
    /// Youngest age the picker offers. Child privacy rules (COPPA) start below it.
    static let minimumAge = 13
    static let oldestYear = 1920

    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date, calendar: Calendar = .gregorian) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 0, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    func date(calendar: Calendar = .gregorian) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    static func allowed(asOf now: Date = Date(), calendar: Calendar = .gregorian) -> ClosedRange<Date> {
        let oldest = Birthday(year: oldestYear, month: 1, day: 1).date(calendar: calendar) ?? .distantPast
        let youngest = calendar.date(byAdding: .year, value: -minimumAge, to: now) ?? now
        return oldest...max(oldest, youngest)
    }
}

extension Calendar {
    static var gregorian: Calendar { Calendar(identifier: .gregorian) }
}
