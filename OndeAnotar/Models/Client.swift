import Foundation
import SwiftData

/// A client of the consultancy: one person, a couple or a self-employed professional.
///
/// Every property has a default value and every relationship is optional, so the
/// model stays compatible with a future iCloud (CloudKit) sync.
@Model
final class Client {
    /// Internal identifier created on registration. Never changes, not even through backup and restore.
    var id: UUID = UUID()
    /// Arrival order (the 26th, the 30th client…). Chosen by Marina, never reused.
    /// A prospect ("paquerinha") has no number (0) until it becomes a client.
    var number: Int = 0
    var stageRaw: String = ClientStage.client.rawValue
    /// When a prospect became a client.
    var convertedAt: Date?
    var name: String = ""
    var kindRaw: String = ClientKind.individual.rawValue
    var genderRaw: String = Gender.unspecified.rawValue
    var birthday: Date?
    var phone: String = ""
    var email: String = ""

    // Address, filled by hand or from the postal code (CEP).
    var postalCode: String = ""
    var street: String = ""
    var streetNumber: String = ""
    var complement: String = ""
    var neighborhood: String = ""
    var city: String = ""
    var stateCode: String = ""

    var notes: String = ""
    /// Where the client came from ("Instagram", "Indicação"…). Picked from the values
    /// already used, so the same origin is always written the same way.
    var origin: String = ""
    var isArchived: Bool = false

    /// Days between contacts before the app reminds Marina. 0 uses the default from Settings.
    var contactIntervalDays: Int = 0
    /// Turns the contact reminders and the "Hora de falar" filter on or off for this client.
    var remindersEnabled: Bool = true
    var createdAt: Date = Date.now

    /// Optional spreadsheet link: Google Sheets or anywhere else.
    var spreadsheetURL: String = ""
    var spreadsheetName: String = ""
    /// Optional spreadsheet attached as a file.
    @Attribute(.externalStorage) var spreadsheetFile: Data?
    var spreadsheetFileName: String = ""

    @Relationship(deleteRule: .cascade, inverse: \Person.client)
    var people: [Person]? = []
    @Relationship(deleteRule: .cascade, inverse: \Meeting.client)
    var meetings: [Meeting]? = []
    @Relationship(deleteRule: .cascade, inverse: \Contact.client)
    var contacts: [Contact]? = []
    @Relationship(deleteRule: .cascade, inverse: \Gift.client)
    var gifts: [Gift]? = []

    /// Prospects only: the registered client who is responsible for this prospect.
    /// Every new prospect has one; prospects from before build 4 are asked for one.
    var responsibleClient: Client?
    /// Clients only: the prospects this client is responsible for.
    @Relationship(deleteRule: .nullify, inverse: \Client.responsibleClient)
    var managedProspects: [Client]? = []

    init(number: Int = 0, name: String = "", kind: ClientKind = .individual, stage: ClientStage = .client) {
        self.id = UUID()
        self.number = stage == .prospect ? 0 : number
        self.name = name
        self.kindRaw = kind.rawValue
        self.stageRaw = stage.rawValue
        self.createdAt = .now
    }
}

/// Each person in a couple, with their own birthday and gender.
@Model
final class Person {
    var id: UUID = UUID()
    var name: String = ""
    var genderRaw: String = Gender.unspecified.rawValue
    var birthday: Date?
    var phone: String = ""
    var email: String = ""
    var position: Int = 0
    var client: Client?

    init(name: String = "", position: Int = 0) {
        self.id = UUID()
        self.name = name
        self.position = position
    }

    var gender: Gender {
        get { Gender(rawValue: genderRaw) ?? .unspecified }
        set { genderRaw = newValue.rawValue }
    }
}

/// One session with the client. A meeting without notes is a draft.
@Model
final class Meeting {
    var id: UUID = UUID()
    var number: Int = 1
    var date: Date = Date.now
    var notes: String = ""
    /// Optional link to the spreadsheet used in this meeting.
    var spreadsheetURL: String = ""
    var isDraft: Bool = false
    /// When Marina agreed to talk again. `nil` follows the client's usual interval.
    var nextContactDate: Date?
    var createdAt: Date = Date.now
    var client: Client?

    init() {
        self.id = UUID()
        self.createdAt = .now
    }
}

/// A contact outside meetings: WhatsApp, a call, an e-mail…
@Model
final class Contact {
    var id: UUID = UUID()
    var date: Date = Date.now
    var channelRaw: String = ContactChannel.whatsapp.rawValue
    var summary: String = ""
    var client: Client?

    init() { self.id = UUID() }

    var channel: ContactChannel {
        get { ContactChannel(rawValue: channelRaw) ?? .other }
        set { channelRaw = newValue.rawValue }
    }
}

/// A gift sent to the client. A client can receive many.
@Model
final class Gift {
    var id: UUID = UUID()
    var date: Date = Date.now
    var title: String = ""
    var occasion: String = ""
    var value: Double?
    var client: Client?

    init() { self.id = UUID() }
}
