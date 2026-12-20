import Testing
@testable import OndeAnotar

@Suite("Input masks")
struct InputMaskTests {
    @Test("Phone formats as it is typed", arguments: [
        ("", ""),
        ("3", "(3"),
        ("31", "(31"),
        ("319", "(31) 9"),
        ("3132345678", "(31) 3234-5678"),
        ("31999991234", "(31) 99999-1234"),
        ("(31) 99999-12345", "(31) 99999-1234"),
    ])
    func phone(input: String, expected: String) {
        #expect(InputMask.phone.apply(input) == expected)
    }

    @Test func phoneCompleteness() {
        #expect(InputMask.phone.isComplete("(31) 3234-5678"))
        #expect(InputMask.phone.isComplete("(31) 99999-1234"))
        #expect(!InputMask.phone.isComplete("(31) 9999"))
    }

    @Test("CEP keeps 8 digits with a dash", arguments: [
        ("30140", "30140"),
        ("301400", "30140-0"),
        ("30140071", "30140-071"),
        ("30140-0719", "30140-071"),
    ])
    func postalCode(input: String, expected: String) {
        #expect(InputMask.postalCode.apply(input) == expected)
    }

    @Test("Date inserts slashes", arguments: [
        ("19", "19"),
        ("191", "19/1"),
        ("1910", "19/10"),
        ("19101989", "19/10/1989"),
        ("191019891", "19/10/1989"),
    ])
    func date(input: String, expected: String) {
        #expect(InputMask.date.apply(input) == expected)
    }

    @Test func dateCompleteness() {
        #expect(InputMask.date.isComplete("19/10/1989"))
        #expect(!InputMask.date.isComplete("31/02/1990"))
        #expect(!InputMask.date.isComplete("19/10/89"))
        #expect(!InputMask.date.isComplete("19/13/1989"))
    }

    @Test func email() {
        #expect(InputMask.email.apply(" Ana.Lima@Exemplo.com ") == "ana.lima@exemplo.com")
        #expect(InputMask.email.isComplete("ana@exemplo.com"))
        #expect(!InputMask.email.isComplete("ana@exemplo"))
        #expect(!InputMask.email.isComplete("ana.exemplo.com"))
    }
}
