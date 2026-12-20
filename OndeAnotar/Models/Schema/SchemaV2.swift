import Foundation
import SwiftData

/// The models of build 2 and build 3, frozen (December 2026). Build 4 added the
/// responsible client of a prospect and "De onde veio" (`SchemaV3`).
///
/// These copies exist so SwiftData can recognize stores written by builds 2 and 3 and
/// migrate them. Never edit them: they must stay exactly as those builds wrote the data
/// (`DataSafetyTests.schemaV2MatchesBuild2Store` checks it).
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Client.self, Person.self, Meeting.self, Contact.self, Gift.self]
    }

    @Model
    final class Client {
        var id: UUID = UUID()
        var number: Int = 0
        var stageRaw: String = "client"
        var convertedAt: Date?
        var name: String = ""
        var kindRaw: String = "individual"
        var genderRaw: String = "unspecified"
        var birthday: Date?
        var phone: String = ""
        var email: String = ""
        var postalCode: String = ""
        var street: String = ""
        var streetNumber: String = ""
        var complement: String = ""
        var neighborhood: String = ""
        var city: String = ""
        var stateCode: String = ""
        var notes: String = ""
        var isArchived: Bool = false
        var contactIntervalDays: Int = 0
        var remindersEnabled: Bool = true
        var createdAt: Date = Date.now
        var spreadsheetURL: String = ""
        var spreadsheetName: String = ""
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

        init() {}
    }

    @Model
    final class Person {
        var id: UUID = UUID()
        var name: String = ""
        var genderRaw: String = "unspecified"
        var birthday: Date?
        var phone: String = ""
        var email: String = ""
        var position: Int = 0
        var client: Client?

        init() {}
    }

    @Model
    final class Meeting {
        var id: UUID = UUID()
        var number: Int = 1
        var date: Date = Date.now
        var notes: String = ""
        var spreadsheetURL: String = ""
        var isDraft: Bool = false
        var nextContactDate: Date?
        var createdAt: Date = Date.now
        var client: Client?

        init() {}
    }

    @Model
    final class Contact {
        var id: UUID = UUID()
        var date: Date = Date.now
        var channelRaw: String = "whatsapp"
        var summary: String = ""
        var client: Client?

        init() {}
    }

    @Model
    final class Gift {
        var id: UUID = UUID()
        var date: Date = Date.now
        var title: String = ""
        var occasion: String = ""
        var value: Double?
        var client: Client?

        init() {}
    }
}
