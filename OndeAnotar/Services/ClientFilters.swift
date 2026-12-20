import Foundation
import Observation

/// State shared between the app menu and the window.
@MainActor @Observable
final class AppState {
    /// The registration sheet to open: a new client or a new prospect.
    var newRecord: ClientStage?
    /// A message shown once when the window opens (e.g. data brought back from build 1).
    var notice: Notice?

    struct Notice: Equatable {
        var title: String
        var message: String
    }
}

/// Ready-made "attention" filters in the sidebar.
enum AttentionFilter: String, CaseIterable, Identifiable {
    case contactDue, birthdayIn30Days, noMeetings, archived

    var id: String { rawValue }

    var title: String {
        switch self {
        case .contactDue: "Hora de falar"
        case .birthdayIn30Days: "Aniversário em 30 dias"
        case .noMeetings: "Ainda sem encontros"
        case .archived: "Arquivados"
        }
    }

    /// "Hora de falar" uses each client's own interval (or the default from Settings).
    func matches(_ client: Client, today: Date = .now, settings: ReminderSettings = .load()) -> Bool {
        switch self {
        case .contactDue:
            return client.isContactDue(settings, today: today)
        case .birthdayIn30Days:
            return client.daysUntilBirthday <= 30
        case .noMeetings:
            return client.meetingCount == 0
        case .archived:
            return client.isArchived
        }
    }
}

@MainActor @Observable
final class ClientFilters {
    var stateCode: String?
    var kind: ClientKind?
    var attention: AttentionFilter?

    var isActive: Bool { stateCode != nil || kind != nil || attention != nil }

    func reset() {
        stateCode = nil
        kind = nil
        attention = nil
    }

    /// Archived clients only show up with the "Arquivados" filter.
    func includes(_ client: Client) -> Bool {
        if attention == .archived {
            guard client.isArchived else { return false }
        } else if client.isArchived {
            return false
        }
        if let stateCode, client.stateCode != stateCode { return false }
        if let kind, client.kind != kind { return false }
        if let attention, attention != .archived, !attention.matches(client) { return false }
        return true
    }
}
