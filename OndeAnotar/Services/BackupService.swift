import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Full JSON backup: every client with people, meetings, contacts, gifts and attached
/// spreadsheets. Restoring never deletes anything: it only adds clients whose ID is new.
enum BackupService {
    struct Archive: Codable {
        var version = 4
        var exportedAt: Date
        var highestIssuedNumber: Int
        var clients: [ClientRecord]
    }

    struct ClientRecord: Codable {
        var id: UUID
        var number: Int
        var name: String
        var kind: String
        var gender: String
        var birthday: Date?
        var phone: String
        var email: String
        var postalCode: String
        var street: String
        var streetNumber: String
        var complement: String
        var neighborhood: String
        var city: String
        var stateCode: String
        var notes: String
        var isArchived: Bool
        var createdAt: Date
        var spreadsheetURL: String
        var spreadsheetName: String
        var spreadsheetFile: Data?
        var spreadsheetFileName: String
        var people: [PersonRecord]
        var meetings: [MeetingRecord]
        var contacts: [ContactRecord]
        var gifts: [GiftRecord]
        // Added in version 3; missing in older backups.
        var stage: String?
        var convertedAt: Date?
        var contactIntervalDays: Int?
        var remindersEnabled: Bool?
        // Added in version 4.
        var origin: String?
        /// ID of the responsible client of a prospect.
        var responsibleClientID: UUID?
    }

    struct PersonRecord: Codable {
        var id: UUID, name: String, gender: String, birthday: Date?, phone: String, email: String, position: Int
    }

    struct MeetingRecord: Codable {
        var id: UUID, number: Int, date: Date, notes: String, spreadsheetURL: String, isDraft: Bool, createdAt: Date
        var nextContactDate: Date?
    }

    struct ContactRecord: Codable {
        var id: UUID, date: Date, channel: String, summary: String
    }

    struct GiftRecord: Codable {
        var id: UUID, date: Date, title: String, occasion: String, value: Double?
    }

    /// What to do when a restored client's number already belongs to someone in the app.
    enum NumberConflictPolicy {
        /// Leave the restored client out (a backup that was already restored once).
        case skip
        /// Same number and same name is the same client: keep the one in the app. A different
        /// name is someone else: import it anyway, so nothing is lost, and report the number.
        case keepUnlessSameName
    }

    struct RestoreResult {
        var imported = 0
        var alreadyPresent = 0
        var numberConflicts: [Int] = []
        /// Imported although another client already had the number (`keepUnlessSameName`).
        var sharedNumbers: [Int] = []
        var highestNumber = 0

        var message: String {
            var m = "\(imported) cliente(s) restaurado(s)."
            if alreadyPresent > 0 { m += " \(alreadyPresent) já estavam no app e foram mantidos." }
            if !numberConflicts.isEmpty {
                m += " Não restaurados porque o número já é de outro cliente: "
                m += numberConflicts.map { "nº \($0)" }.joined(separator: ", ") + "."
            }
            if !sharedNumbers.isEmpty {
                m += " Confira os números repetidos: "
                m += sharedNumbers.map { "nº \($0)" }.joined(separator: ", ") + "."
            }
            return m
        }
    }

    static func export(_ clients: [Client], highestIssued: Int) throws -> Data {
        let records = clients.sorted { $0.number < $1.number }.map { c in
            ClientRecord(
                id: c.id, number: c.number, name: c.name, kind: c.kindRaw, gender: c.genderRaw,
                birthday: c.birthday, phone: c.phone, email: c.email, postalCode: c.postalCode,
                street: c.street, streetNumber: c.streetNumber, complement: c.complement,
                neighborhood: c.neighborhood, city: c.city, stateCode: c.stateCode, notes: c.notes,
                isArchived: c.isArchived, createdAt: c.createdAt, spreadsheetURL: c.spreadsheetURL,
                spreadsheetName: c.spreadsheetName, spreadsheetFile: c.spreadsheetFile,
                spreadsheetFileName: c.spreadsheetFileName,
                people: c.sortedPeople.map {
                    PersonRecord(id: $0.id, name: $0.name, gender: $0.genderRaw, birthday: $0.birthday,
                                 phone: $0.phone, email: $0.email, position: $0.position)
                },
                meetings: (c.meetings ?? []).map {
                    MeetingRecord(id: $0.id, number: $0.number, date: $0.date, notes: $0.notes,
                                  spreadsheetURL: $0.spreadsheetURL, isDraft: $0.isDraft, createdAt: $0.createdAt,
                                  nextContactDate: $0.nextContactDate)
                },
                contacts: (c.contacts ?? []).map {
                    ContactRecord(id: $0.id, date: $0.date, channel: $0.channelRaw, summary: $0.summary)
                },
                gifts: (c.gifts ?? []).map {
                    GiftRecord(id: $0.id, date: $0.date, title: $0.title, occasion: $0.occasion, value: $0.value)
                },
                stage: c.stageRaw,
                convertedAt: c.convertedAt,
                contactIntervalDays: c.contactIntervalDays,
                remindersEnabled: c.remindersEnabled,
                origin: c.origin,
                responsibleClientID: c.responsibleClient?.id
            )
        }
        let highest = max(highestIssued, clients.map(\.number).max() ?? 0)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Archive(exportedAt: .now, highestIssuedNumber: highest, clients: records))
    }

    static func restore(_ data: Data, into context: ModelContext) throws -> RestoreResult {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try restore(decoder.decode(Archive.self, from: data), into: context)
    }

    static func restore(
        _ archive: Archive,
        into context: ModelContext,
        onNumberConflict policy: NumberConflictPolicy = .skip
    ) throws -> RestoreResult {
        let existing = try context.fetch(FetchDescriptor<Client>())
        var ids = Set(existing.map(\.id))
        var namesByNumber: [Int: Set<String>] = [:]
        for client in existing where client.stage == .client {
            namesByNumber[client.number, default: []].insert(client.name.comparableKey)
        }
        var result = RestoreResult(highestNumber: archive.highestIssuedNumber)
        var restored: [Client] = []

        for record in archive.clients {
            if ids.contains(record.id) { result.alreadyPresent += 1; continue }
            let stage = record.stage.flatMap(ClientStage.init(rawValue:)) ?? .client
            if stage == .client, let names = namesByNumber[record.number] {
                switch policy {
                case .skip:
                    result.numberConflicts.append(record.number)
                    continue
                case .keepUnlessSameName:
                    if names.contains(record.name.comparableKey) { result.alreadyPresent += 1; continue }
                    result.sharedNumbers.append(record.number)
                }
            }

            let client = Client(number: record.number, name: record.name, stage: stage)
            context.insert(client)
            client.id = record.id
            client.kindRaw = record.kind
            client.genderRaw = record.gender
            client.birthday = record.birthday
            client.phone = record.phone
            client.email = record.email
            client.postalCode = record.postalCode
            client.street = record.street
            client.streetNumber = record.streetNumber
            client.complement = record.complement
            client.neighborhood = record.neighborhood
            client.city = record.city
            client.stateCode = record.stateCode
            client.notes = record.notes
            client.isArchived = record.isArchived
            client.createdAt = record.createdAt
            client.spreadsheetURL = record.spreadsheetURL
            client.spreadsheetName = record.spreadsheetName
            client.spreadsheetFile = record.spreadsheetFile
            client.spreadsheetFileName = record.spreadsheetFileName
            client.convertedAt = record.convertedAt
            client.contactIntervalDays = record.contactIntervalDays ?? 0
            client.remindersEnabled = record.remindersEnabled ?? true
            client.origin = record.origin ?? ""
            restored.append(client)

            for p in record.people {
                let person = Person(name: p.name, position: p.position)
                context.insert(person)
                person.id = p.id
                person.genderRaw = p.gender
                person.birthday = p.birthday
                person.phone = p.phone
                person.email = p.email
                person.client = client
            }
            for m in record.meetings {
                let meeting = Meeting()
                context.insert(meeting)
                meeting.id = m.id
                meeting.number = m.number
                meeting.date = m.date
                meeting.notes = m.notes
                meeting.spreadsheetURL = m.spreadsheetURL
                meeting.isDraft = m.isDraft
                meeting.createdAt = m.createdAt
                meeting.nextContactDate = m.nextContactDate
                meeting.client = client
            }
            for k in record.contacts {
                let contact = Contact()
                context.insert(contact)
                contact.id = k.id
                contact.date = k.date
                contact.channelRaw = k.channel
                contact.summary = k.summary
                contact.client = client
            }
            for g in record.gifts {
                let gift = Gift()
                context.insert(gift)
                gift.id = g.id
                gift.date = g.date
                gift.title = g.title
                gift.occasion = g.occasion
                gift.value = g.value
                gift.client = client
            }
            ids.insert(record.id)
            if stage == .client { namesByNumber[record.number, default: []].insert(record.name.comparableKey) }
            result.imported += 1
        }
        // Responsible clients last: the client may come later in the file or already be in the app.
        let responsibleIDs = Dictionary(archive.clients.compactMap { r in r.responsibleClientID.map { (r.id, $0) } },
                                        uniquingKeysWith: { first, _ in first })
        if !responsibleIDs.isEmpty {
            let everyone = Dictionary(try context.fetch(FetchDescriptor<Client>()).map { ($0.id, $0) },
                                      uniquingKeysWith: { first, _ in first })
            for client in restored {
                if let id = responsibleIDs[client.id] { client.responsibleClient = everyone[id] }
            }
        }
        try context.save()
        return result
    }
}

/// Generic document used to export JSON or CSV through the macOS save panel.
struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
