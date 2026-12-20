import Foundation

enum Datas {
    static let locale = Locale(identifier: "pt_BR")

    /// Dias até o próximo aniversário (0 = hoje). Ignora o ano da data.
    static func diasAteAniversario(_ data: Date, hoje: Date = .now, calendario: Calendar = .current) -> Int {
        let comps = calendario.dateComponents([.month, .day], from: data)
        let inicio = calendario.startOfDay(for: hoje)
        guard let proximo = calendario.nextDate(
            after: inicio.addingTimeInterval(-1),
            matching: comps,
            matchingPolicy: .nextTimePreservingSmallerComponents
        ) else { return Int.max }
        return calendario.dateComponents([.day], from: inicio, to: calendario.startOfDay(for: proximo)).day ?? Int.max
    }

    /// "14/01"
    static func diaMes(_ data: Date) -> String {
        data.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(locale))
    }

    /// "14/01/2026"
    static func curta(_ data: Date) -> String {
        data.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(locale))
    }

    /// "janeiro"
    static func mes(_ data: Date) -> String {
        data.formatted(.dateTime.month(.wide).locale(locale)).capitalized(with: locale)
    }

    /// "hoje", "ontem", "há 12 dias"
    static func haQuanto(_ data: Date, hoje: Date = .now, calendario: Calendar = .current) -> String {
        let n = calendario.dateComponents([.day], from: calendario.startOfDay(for: data), to: calendario.startOfDay(for: hoje)).day ?? 0
        switch n {
        case ..<(-1): return "daqui a \(-n) dias"
        case -1: return "amanhã"
        case 0: return "hoje"
        case 1: return "ontem"
        default: return "há \(n) dias"
        }
    }

    static func diasDesde(_ data: Date, hoje: Date = .now, calendario: Calendar = .current) -> Int {
        calendario.dateComponents([.day], from: calendario.startOfDay(for: data), to: calendario.startOfDay(for: hoje)).day ?? 0
    }

    /// "hoje", "amanhã", "em 25 dias"
    static func emQuantos(dias: Int) -> String {
        switch dias {
        case 0: "hoje"
        case 1: "amanhã"
        default: "em \(dias) dias"
        }
    }
}
