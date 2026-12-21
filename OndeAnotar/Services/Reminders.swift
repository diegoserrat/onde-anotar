import Foundation

/// How often Marina wants to talk to clients and prospects, and how early birthdays
/// are announced. Stored in UserDefaults and edited in Settings (⌘,). Alerts live
/// inside the app ("Hora de falar", the alerts on the Paquerinhas and Aniversários
/// screens, the sidebar badges); the app never sends Mac notifications.
struct ReminderSettings: Equatable, Sendable {
    enum Keys {
        static let clientIntervalDays = "reminders.clientIntervalDays"
        static let prospectIntervalDays = "reminders.prospectIntervalDays"
        static let birthdayAlertsEnabled = "reminders.birthdayAlertsEnabled"
        static let birthdayLeadDays = "reminders.birthdayLeadDays"
    }

    static let defaultClientIntervalDays = 30
    /// Talk to a prospect at least once a month (changed from one week in build 5).
    static let defaultProspectIntervalDays = 30
    /// Announce a birthday one week before.
    static let defaultBirthdayLeadDays = 7

    var clientIntervalDays = defaultClientIntervalDays
    var prospectIntervalDays = defaultProspectIntervalDays
    var birthdayAlertsEnabled = true
    /// Days before a birthday when the alert starts. 0 announces it on the day only.
    var birthdayLeadDays = defaultBirthdayLeadDays

    static func load(from defaults: UserDefaults = AppDefaults.store) -> ReminderSettings {
        func int(_ key: String, _ fallback: Int) -> Int {
            let value = defaults.integer(forKey: key)
            return value > 0 ? value : fallback
        }
        return ReminderSettings(
            clientIntervalDays: int(Keys.clientIntervalDays, defaultClientIntervalDays),
            prospectIntervalDays: int(Keys.prospectIntervalDays, defaultProspectIntervalDays),
            birthdayAlertsEnabled: defaults.object(forKey: Keys.birthdayAlertsEnabled) as? Bool ?? true,
            // 0 ("no dia") is a valid choice, so only a missing value falls back to the default.
            birthdayLeadDays: (defaults.object(forKey: Keys.birthdayLeadDays) as? Int).map { max(0, $0) }
                ?? defaultBirthdayLeadDays
        )
    }

    /// Whether a birthday `daysUntil` days away is announced now.
    func announcesBirthday(inDays daysUntil: Int) -> Bool {
        birthdayAlertsEnabled && daysUntil <= birthdayLeadDays
    }
}

/// How early a birthday is announced, offered in Settings.
enum BirthdayLead {
    static let options = [0, 1, 3, 7, 15, 30]

    /// "No dia", "1 dia antes", "1 semana antes"…
    static func title(_ days: Int) -> String {
        switch days {
        case 0: "No dia"
        case 1: "1 dia antes"
        case 7: "1 semana antes"
        case 14: "2 semanas antes"
        case 30: "1 mês antes"
        default: "\(days) dias antes"
        }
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
