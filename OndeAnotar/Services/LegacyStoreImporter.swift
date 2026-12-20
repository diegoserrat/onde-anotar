import Foundation
import SwiftData

/// Brings back what Marina saved with build 1, whose store had another name
/// ("OndeAnotar") and Portuguese entities.
///
/// The old store is never changed or deleted: the importer reads a copy of it. Clients are
/// matched by ID, so running it again adds nothing twice. It runs once per Mac; the marker
/// is written only after a successful import, so a failure is retried on the next launch.
enum LegacyStoreImporter {
    static let doneKey = "storeMigration.build1Imported"
    /// Build 1's key for the highest client number ever issued.
    static let legacyHighestIssuedKey = "numeracao.maiorEmitido"
    static let storeName = "OndeAnotar"

    /// Where build 1 kept its store (inside the app's sandbox container).
    static var defaultStoreURL: URL {
        ModelConfiguration(storeName, schema: Schema(versionedSchema: LegacyStoreV1.self), cloudKitDatabase: .none).url
    }

    /// Imports the build 1 store into `context` if there is one and it was not imported yet.
    /// Returns what happened, or `nil` when there was nothing to do.
    static func importIfNeeded(
        from storeURL: URL = defaultStoreURL,
        into context: ModelContext,
        defaults: UserDefaults = AppDefaults.store,
        legacyDefaults: UserDefaults = .standard
    ) throws -> BackupService.RestoreResult? {
        guard !defaults.bool(forKey: doneKey),
              FileManager.default.fileExists(atPath: storeURL.path(percentEncoded: false))
        else { return nil }

        let records = try readClients(from: storeURL)
        let highest = max(records.map(\.number).max() ?? 0, legacyDefaults.integer(forKey: legacyHighestIssuedKey))
        let archive = BackupService.Archive(exportedAt: .now, highestIssuedNumber: highest, clients: records)
        let result = try BackupService.restore(archive, into: context, onNumberConflict: .keepUnlessSameName)
        ClientNumbering.register(result.highestNumber, defaults: defaults)
        defaults.set(true, forKey: doneKey)
        return result
    }

    /// Reads every client of a build 1 store, working on a temporary copy of its files.
    static func readClients(from storeURL: URL) throws -> [BackupService.ClientRecord] {
        let fileManager = FileManager.default
        let folder = fileManager.temporaryDirectory.appending(path: "LegacyStore-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: folder) }

        let copy = folder.appending(path: storeURL.lastPathComponent)
        try StoreFiles.copy(storeAt: storeURL, to: copy)

        let schema = Schema(versionedSchema: LegacyStoreV1.self)
        let configuration = ModelConfiguration(storeName, schema: schema, url: copy, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: configuration)
        let context = ModelContext(container)
        return try context.fetch(FetchDescriptor<LegacyStoreV1.Cliente>()).map(record)
    }

    // MARK: Mapping build 1 → current

    static func record(_ c: LegacyStoreV1.Cliente) -> BackupService.ClientRecord {
        BackupService.ClientRecord(
            id: c.id, number: c.numero, name: c.nome,
            kind: kind(c.tipoRaw).rawValue, gender: gender(c.generoRaw).rawValue,
            birthday: c.aniversario, phone: c.telefone, email: c.email,
            // Build 1 had a single address line; it goes to the street field.
            postalCode: "", street: c.endereco, streetNumber: "", complement: "", neighborhood: "",
            city: c.cidade, stateCode: c.uf, notes: c.observacoes, isArchived: c.arquivado,
            createdAt: c.criadoEm, spreadsheetURL: c.planilhaURL, spreadsheetName: c.planilhaNome,
            spreadsheetFile: c.planilhaArquivo, spreadsheetFileName: c.planilhaArquivoNome,
            people: (c.pessoas ?? []).map {
                BackupService.PersonRecord(id: $0.id, name: $0.nome, gender: gender($0.generoRaw).rawValue,
                                           birthday: $0.aniversario, phone: $0.telefone, email: $0.email,
                                           position: $0.ordem)
            },
            meetings: (c.encontros ?? []).map {
                BackupService.MeetingRecord(id: $0.id, number: $0.numero, date: $0.data, notes: $0.anotacoes,
                                            spreadsheetURL: $0.planilhaURL, isDraft: $0.rascunho,
                                            createdAt: $0.criadoEm, nextContactDate: nil)
            },
            contacts: (c.contatos ?? []).map {
                BackupService.ContactRecord(id: $0.id, date: $0.data, channel: channel($0.meioRaw).rawValue,
                                            summary: $0.resumo)
            },
            gifts: (c.presentes ?? []).map {
                BackupService.GiftRecord(id: $0.id, date: $0.data, title: $0.descricao, occasion: $0.ocasiao,
                                         value: $0.valor)
            },
            stage: ClientStage.client.rawValue, convertedAt: nil, contactIntervalDays: 0, remindersEnabled: true
        )
    }

    static func kind(_ raw: String) -> ClientKind {
        switch raw {
        case "casal": .couple
        case "autonomo": .selfEmployed
        default: .individual
        }
    }

    static func gender(_ raw: String) -> Gender {
        switch raw {
        case "feminino": .female
        case "masculino": .male
        case "naoBinario": .nonBinary
        default: .unspecified
        }
    }

    static func channel(_ raw: String) -> ContactChannel {
        switch raw {
        case "whatsapp": .whatsapp
        case "ligacao": .call
        case "email": .email
        case "presencial": .inPerson
        case "encontro": .meeting
        default: .other
        }
    }
}
