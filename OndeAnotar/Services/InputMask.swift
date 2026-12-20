import Foundation

/// Formats text as the user types: phone, postal code (CEP), date and e-mail.
enum InputMask: Sendable {
    /// (31) 99999-9999 or (31) 9999-9999
    case phone
    /// 30140-071
    case postalCode
    /// 19/10/1989
    case date
    /// 19/10: birthdays are kept as day and month only.
    case birthday
    /// Lowercase, no spaces.
    case email

    var placeholder: String {
        switch self {
        case .phone: "(31) 99999-9999"
        case .postalCode: "00000-000"
        case .date: "dd/mm/aaaa"
        case .birthday: "dd/mm"
        case .email: "nome@exemplo.com"
        }
    }

    /// Message shown under a field whose text is not complete.
    var invalidMessage: String {
        switch self {
        case .phone: "Telefone incompleto: use DDD e número."
        case .postalCode: "O CEP tem 8 números."
        case .date: "Data inválida. Use dia/mês/ano, como 19/10/1989."
        case .birthday: "Data inválida. Use dia/mês, como 19/10."
        case .email: "E-mail inválido."
        }
    }

    func apply(_ text: String) -> String {
        switch self {
        case .phone: Self.formatPhone(text)
        case .postalCode: Self.formatPostalCode(text)
        case .date: Self.formatDate(text)
        case .birthday: Self.formatDayMonth(text)
        case .email: text.filter { !$0.isWhitespace }.lowercased()
        }
    }

    /// Whether the text is a full, valid value. Empty text is never complete.
    func isComplete(_ text: String) -> Bool {
        switch self {
        case .phone:
            let n = text.filter(\.isNumber).count
            return n == 10 || n == 11
        case .postalCode:
            return text.filter(\.isNumber).count == 8
        case .date:
            return Dates.parseTyped(text) != nil
        case .birthday:
            return Dates.parseBirthday(text) != nil
        case .email:
            return text.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]{2,}$"#, options: .regularExpression) != nil
        }
    }

    // MARK: Formatting

    private static func formatPhone(_ text: String) -> String {
        let digits = Array(text.filter(\.isNumber).prefix(11))
        guard !digits.isEmpty else { return "" }
        var result = "(" + String(digits.prefix(2))
        guard digits.count > 2 else { return result }
        result += ") "
        let rest = digits.dropFirst(2)
        let split = digits.count == 11 ? 5 : 4
        result += String(rest.prefix(split))
        if rest.count > split { result += "-" + String(rest.dropFirst(split)) }
        return result
    }

    private static func formatPostalCode(_ text: String) -> String {
        let digits = Array(text.filter(\.isNumber).prefix(8))
        guard digits.count > 5 else { return String(digits) }
        return String(digits.prefix(5)) + "-" + String(digits.dropFirst(5))
    }

    private static func formatDayMonth(_ text: String) -> String {
        let digits = Array(text.filter(\.isNumber).prefix(4))
        guard digits.count > 2 else { return String(digits) }
        return String(digits.prefix(2)) + "/" + String(digits.dropFirst(2))
    }

    private static func formatDate(_ text: String) -> String {
        let digits = Array(text.filter(\.isNumber).prefix(8))
        var result = ""
        for (i, d) in digits.enumerated() {
            if i == 2 || i == 4 { result.append("/") }
            result.append(d)
        }
        return result
    }
}
