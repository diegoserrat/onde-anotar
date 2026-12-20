import Foundation

/// How often Marina wants to talk to clients and prospects. Stored in
/// UserDefaults and edited in Settings (⌘,). Reminders live inside the app
/// (the "Hora de falar" filter and the alert on the Paquerinhas screen);
/// the app never sends Mac notifications.
struct ReminderSettings: Equatable, Sendable {
    enum Keys {
        static let clientIntervalDays = "reminders.clientIntervalDays"
        static let prospectIntervalDays = "reminders.prospectIntervalDays"
    }

    static let defaultClientIntervalDays = 30
    static let defaultProspectIntervalDays = 7

    var clientIntervalDays = defaultClientIntervalDays
    var prospectIntervalDays = defaultProspectIntervalDays

    static func load(from defaults: UserDefaults = AppDefaults.store) -> ReminderSettings {
        func int(_ key: String, _ fallback: Int) -> Int {
            let value = defaults.integer(forKey: key)
            return value > 0 ? value : fallback
        }
        return ReminderSettings(
            clientIntervalDays: int(Keys.clientIntervalDays, defaultClientIntervalDays),
            prospectIntervalDays: int(Keys.prospectIntervalDays, defaultProspectIntervalDays)
        )
    }
}

/// Intervals offered in the client form and in Settings.
enum ReminderInterval {
    static let options = [3, 7, 15, 30, 45, 60, 90, 180]

    /// "1 semana", "1 mês", "45 dias"…
    static func title(_ days: Int) -> String {
        switch days {
        case 7: "1 semana"
        case 14: "2 semanas"
        case 30: "1 mês"
        case 60: "2 meses"
        case 90: "3 meses"
        case 180: "6 meses"
        case 365: "1 ano"
        default: "\(days) dias"
        }
    }
}

/// When the next contact is due, in words: "atrasado há 3 dias", "hoje", "em 5 dias".
enum ContactDueText {
    static func describe(daysUntil days: Int) -> String {
        switch days {
        case ..<(-1): "atrasado há \(-days) dias"
        case -1: "atrasado desde ontem"
        case 0: "hoje"
        case 1: "amanhã"
        default: "em \(days) dias"
        }
    }
}
