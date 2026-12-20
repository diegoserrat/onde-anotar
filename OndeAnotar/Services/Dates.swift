import Foundation

/// Date formatting and calculations, always in Brazilian Portuguese.
enum Dates {
    static let locale = Locale(identifier: "pt_BR")

    /// Days until the next birthday (0 = today). The year of `date` is ignored.
    static func daysUntilBirthday(_ date: Date, today: Date = .now, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.month, .day], from: date)
        let start = calendar.startOfDay(for: today)
        guard let next = calendar.nextDate(
            after: start.addingTimeInterval(-1),
            matching: components,
            matchingPolicy: .nextTimePreservingSmallerComponents
        ) else { return Int.max }
        return calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: next)).day ?? Int.max
    }

    /// "14/01"
    static func dayMonth(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(locale))
    }

    /// "14/01/2026"
    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(locale))
    }

    /// "Janeiro"
    static func monthName(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).locale(locale)).capitalized(with: locale)
    }

    /// "hoje", "ontem", "há 12 dias"
    static func relativePast(_ date: Date, today: Date = .now, calendar: Calendar = .current) -> String {
        let n = daysSince(date, today: today, calendar: calendar)
        switch n {
        case ..<(-1): return "daqui a \(-n) dias"
        case -1: return "amanhã"
        case 0: return "hoje"
        case 1: return "ontem"
        default: return "há \(n) dias"
        }
    }

    static func daysSince(_ date: Date, today: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: today)).day ?? 0
    }

    /// "hoje", "amanhã", "em 25 dias"
    static func inDays(_ days: Int) -> String {
        switch days {
        case 0: "hoje"
        case 1: "amanhã"
        default: "em \(days) dias"
        }
    }

    /// "19/10/1989", the text shown in masked date fields.
    static func typed(_ date: Date?, calendar: Calendar = .current) -> String {
        guard let date else { return "" }
        let c = calendar.dateComponents([.day, .month, .year], from: date)
        return String(format: "%02d/%02d/%04d", c.day ?? 0, c.month ?? 0, c.year ?? 0)
    }

    /// Year given to a birthday typed as day and month. 2000 is a leap year, so 29/02 fits.
    static let birthdayYear = 2000

    /// "19/10": how a birthday is typed. The year, if any, is not shown.
    static func typedBirthday(_ date: Date?, calendar: Calendar = .current) -> String {
        guard let date else { return "" }
        let c = calendar.dateComponents([.day, .month], from: date)
        return String(format: "%02d/%02d", c.day ?? 0, c.month ?? 0)
    }

    /// Reads a birthday typed as "dd/mm". When it is the same day and month as `existing`,
    /// `existing` is returned as it is, so a year saved before (build 1–3 asked for it) is
    /// not lost by editing something else. Returns `nil` for an impossible date.
    static func parseBirthday(_ text: String, keeping existing: Date? = nil, calendar: Calendar = .current) -> Date? {
        let parts = text.split(separator: "/").map(String.init)
        guard parts.count == 2, let day = Int(parts[0]), let month = Int(parts[1]),
              let date = calendar.date(from: DateComponents(year: birthdayYear, month: month, day: day, hour: 12))
        else { return nil }
        let check = calendar.dateComponents([.day, .month], from: date)
        guard check.day == day, check.month == month else { return nil }
        if let existing {
            let old = calendar.dateComponents([.day, .month], from: existing)
            if old.day == day, old.month == month { return existing }
        }
        return date
    }

    /// Reads "dd/mm/aaaa". Returns `nil` for incomplete or impossible dates (31/02, month 13…).
    static func parseTyped(_ text: String, calendar: Calendar = .current) -> Date? {
        let parts = text.split(separator: "/").map(String.init)
        guard parts.count == 3, parts[2].count == 4,
              let day = Int(parts[0]), let month = Int(parts[1]), let year = Int(parts[2]),
              (1900...2100).contains(year)
        else { return nil }
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else { return nil }
        let check = calendar.dateComponents([.day, .month, .year], from: date)
        guard check.day == day, check.month == month, check.year == year else { return nil }
        return date
    }
}
