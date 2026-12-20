import Foundation
import Testing
@testable import OndeAnotar

@Suite("Dates")
struct DatesTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    private func date(_ day: Int, _ month: Int, _ year: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func daysUntilBirthdayIgnoresTheYear() {
        let today = date(20, 12, 2026)
        #expect(Dates.daysUntilBirthday(date(20, 12, 1990), today: today, calendar: calendar) == 0)
        #expect(Dates.daysUntilBirthday(date(3, 1, 1990), today: today, calendar: calendar) == 14)
        #expect(Dates.daysUntilBirthday(date(19, 12, 1990), today: today, calendar: calendar) == 364)
    }

    @Test func relativePast() {
        let today = date(20, 12, 2026)
        #expect(Dates.relativePast(today, today: today, calendar: calendar) == "hoje")
        #expect(Dates.relativePast(date(19, 12, 2026), today: today, calendar: calendar) == "ontem")
        #expect(Dates.relativePast(date(12, 12, 2026), today: today, calendar: calendar) == "há 8 dias")
    }

    @Test func inDays() {
        #expect(Dates.inDays(0) == "hoje")
        #expect(Dates.inDays(1) == "amanhã")
        #expect(Dates.inDays(14) == "em 14 dias")
    }

    @Test func typedDateRoundTrip() throws {
        let parsed = try #require(Dates.parseTyped("19/10/1989", calendar: calendar))
        #expect(Dates.typed(parsed, calendar: calendar) == "19/10/1989")
        #expect(Dates.parseTyped("29/02/2023", calendar: calendar) == nil)
        #expect(Dates.parseTyped("29/02/2024", calendar: calendar) != nil)
        #expect(Dates.typed(nil) == "")
    }
}
