import CoreData
import Foundation
import SwiftData
import Testing
@testable import OndeAnotar

/// Proves that an update never loses Marina's data. The fixtures in `Fixtures/` are real
/// store files written by the models each build shipped (`scripts/make-store-fixtures.sh`).
@Suite("Data safety across versions", .serialized)
@MainActor
struct DataSafetyTests {
    private let folder: URL
    private let defaults: UserDefaults

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "DataSafety-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let suite = "DataSafetyTests-\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: suite))
    }

    // MARK: Schema guard

    @Test("The frozen SchemaV2 is exactly what builds 2 and 3 wrote")
    func schemaV2MatchesBuild2Store() throws {
        let stored = try storedHashes(fixture: "Build2-OndeAnotarStore.store")
        #expect(try modelHashes(SchemaV2.models) == stored)
    }

    @Test("The current models have not changed without a new schema version")
    func currentSchemaIsFrozen() throws {
        let current = try modelHashes(CurrentSchema.models).mapValues { $0.base64EncodedString() }
        let url = try #require(Bundle(for: FixtureBundle.self).url(forResource: "CurrentSchema-hashes", withExtension: "json"))
        let frozen = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let now = String(decoding: try encoder.encode(current), as: UTF8.self)
        #expect(current == frozen, """
            A model changed, and data saved by the current schema would no longer open as it is.
            Before changing a model: freeze it in SchemaV<N>, add SchemaV<N+1> and a migration stage
            (SchemaVersions.swift), add the fixture of the build being replaced and a test that opens it.
            Then save this in OndeAnotarTests/Fixtures/CurrentSchema-hashes.json:
            \(now)
            """)
    }

    @Test("The legacy models are exactly what build 1 wrote")
    func legacyModelsMatchBuild1Store() throws {
        let stored = try storedHashes(fixture: "Build1-OndeAnotar.store")
        #expect(try modelHashes(LegacyStoreV1.models) == stored)
    }

    // MARK: Build 2 → current

    @Test("A store written by build 2 opens with every field")
    func build2StoreOpensWithEveryField() throws {
        let url = try copyFixture("Build2-OndeAnotarStore.store", as: "OndeAnotarStore.store")
        let container = try Persistence.openStore(at: url)
        let clients = try container.mainContext.fetch(FetchDescriptor<Client>(sortBy: [SortDescriptor(\.name)]))
        #expect(clients.map(\.name) == ["Fixture Cliente", "Fixture Paquerinha"])

        let client = try #require(clients.first)
        #expect(client.id == UUID(uuidString: "B2000000-0000-0000-0000-000000000030"))
        #expect(client.number == 30)
        #expect(client.stage == .client)
        #expect(client.kind == .couple)
        #expect(client.gender == .female)
        #expect(client.birthday == Date(timeIntervalSince1970: 479_433_600))
        #expect(client.phone == "(31) 99999-8888")
        #expect(client.email == "fixture@exemplo.com")
        #expect(client.postalCode == "30130-000")
        #expect(client.street == "Avenida Afonso Pena")
        #expect(client.streetNumber == "1000")
        #expect(client.complement == "Sala 2")
        #expect(client.neighborhood == "Centro")
        #expect(client.city == "Belo Horizonte")
        #expect(client.stateCode == "MG")
        #expect(client.notes == "Cliente do build 2")
        #expect(client.contactIntervalDays == 15)
        #expect(client.remindersEnabled == false)
        #expect(client.convertedAt == Date(timeIntervalSince1970: 1_793_491_200))
        #expect(client.spreadsheetURL == "https://docs.google.com/spreadsheets/d/xyz")
        #expect(client.spreadsheetFile == Data("planilha".utf8))
        #expect(client.spreadsheetFileName == "fixture.xlsx")
        #expect(client.people?.map(\.name) == ["Fernanda"])
        #expect(client.people?.first?.gender == .female)
        let meeting = try #require(client.meetings?.first)
        #expect(meeting.notes == "Primeiro encontro")
        #expect(meeting.nextContactDate == Date(timeIntervalSince1970: 1_796_000_000))
        #expect(client.contacts?.first?.channel == .call)
        #expect(client.contacts?.first?.summary == "Ligação de follow-up")
        #expect(client.gifts?.first?.title == "Livro")
        #expect(client.gifts?.first?.value == 80)

        #expect(client.origin == "")
        #expect(client.responsibleClient == nil)

        let prospect = try #require(clients.last)
        #expect(prospect.stage == .prospect)
        #expect(prospect.number == 0)
        #expect(prospect.contactIntervalDays == 7)
        // Builds 2 and 3 had no responsible client: the prospect is flagged for Marina to choose.
        #expect(prospect.needsResponsibleClient)
    }

    @Test("A store migrated from build 2 saves the new fields and keeps them")
    func migratedBuild2StoreSavesNewFields() throws {
        let url = try copyFixture("Build2-OndeAnotarStore.store", as: "OndeAnotarStore.store")
        do {
            let container = try Persistence.openStore(at: url)
            let clients = try container.mainContext.fetch(FetchDescriptor<Client>())
            let client = try #require(clients.first { $0.number == 30 })
            let prospect = try #require(clients.first { $0.isProspect })
            prospect.responsibleClient = client
            prospect.origin = "Instagram"
            try container.mainContext.save()
        }
        let reopened = try Persistence.openStore(at: url)
        let saved = try reopened.mainContext.fetch(FetchDescriptor<Client>())
        let prospect = try #require(saved.first { $0.isProspect })
        #expect(prospect.responsibleClient?.number == 30)
        #expect(prospect.origin == "Instagram")
        #expect(prospect.contactIntervalDays == 7)
    }

    // MARK: Build 1 → current

    @Test("Build 1's data is brought back with every field")
    func build1StoreIsBroughtBack() throws {
        let legacy = try copyFixture("Build1-OndeAnotar.store", as: "OndeAnotar.store")
        let container = try Persistence.makeInMemoryContainer()
        let result = try #require(try LegacyStoreImporter.importIfNeeded(
            from: legacy, into: container.mainContext, defaults: defaults, legacyDefaults: defaults))
        #expect(result.imported == 3)

        let clients = try container.mainContext.fetch(FetchDescriptor<Client>(sortBy: [SortDescriptor(\.number)]))
        #expect(clients.map(\.number) == [7, 8, 9])

        let couple = clients[0]
        #expect(couple.id == UUID(uuidString: "B1000000-0000-0000-0000-000000000007"))
        #expect(couple.name == "Carla e Bruno Mendes")
        #expect(couple.stage == .client)
        #expect(couple.kind == .couple)
        #expect(couple.birthday == Date(timeIntervalSince1970: 479_433_600))
        #expect(couple.phone == "(31) 98888-7777")
        #expect(couple.email == "carla@exemplo.com")
        #expect(couple.street == "Rua das Flores, 120")
        #expect(couple.city == "Belo Horizonte")
        #expect(couple.stateCode == "MG")
        #expect(couple.notes == "Querem trocar de carro")
        #expect(couple.createdAt == Date(timeIntervalSince1970: 1_793_491_200))
        #expect(couple.spreadsheetURL == "https://docs.google.com/spreadsheets/d/abc")
        #expect(couple.spreadsheetName == "Planejamento Mendes")
        #expect(couple.spreadsheetFile == Data("planilha".utf8))
        #expect(couple.spreadsheetFileName == "mendes.xlsx")

        let people = couple.sortedPeople
        #expect(people.map(\.name) == ["Carla", "Bruno"])
        #expect(people.map(\.gender) == [.female, .male])
        #expect(people[0].birthday == Date(timeIntervalSince1970: 479_433_600))
        #expect(people[1].phone == "(31) 97777-6666")

        let meetings = (couple.meetings ?? []).sorted { $0.number < $1.number }
        #expect(meetings.map(\.number) == [1, 2])
        #expect(meetings[0].notes == "Primeira conversa")
        #expect(meetings[0].date == Date(timeIntervalSince1970: 1_793_836_800))
        #expect(meetings[0].spreadsheetURL == "https://docs.google.com/spreadsheets/d/abc")
        #expect(meetings[1].isDraft)

        #expect(Set((couple.contacts ?? []).map(\.channel)) == [.call, .inPerson])
        #expect(couple.contacts?.first { $0.channel == .call }?.summary == "Ligou para remarcar")
        let gift = try #require(couple.gifts?.first)
        #expect(gift.title == "Vinho")
        #expect(gift.occasion == "Natal")
        #expect(gift.value == 120.5)

        #expect(clients[1].name == "Paulo Lima")
        #expect(clients[1].isArchived)
        #expect(clients[1].gender == .male)
        #expect(clients[2].kind == .selfEmployed)
        #expect(clients[2].gender == .nonBinary)

        #expect(defaults.integer(forKey: ClientNumbering.storageKey) == 9)
    }

    @Test("Build 1's highest issued number carries over")
    func build1HighestIssuedNumberCarriesOver() throws {
        let legacy = try copyFixture("Build1-OndeAnotar.store", as: "OndeAnotar.store")
        defaults.set(25, forKey: LegacyStoreImporter.legacyHighestIssuedKey)
        let container = try Persistence.makeInMemoryContainer()
        _ = try LegacyStoreImporter.importIfNeeded(from: legacy, into: container.mainContext, defaults: defaults, legacyDefaults: defaults)
        #expect(defaults.integer(forKey: ClientNumbering.storageKey) == 25)
    }

    @Test("Build 1's store file is only read, never changed")
    func build1StoreIsNeverChanged() throws {
        let legacy = try copyFixture("Build1-OndeAnotar.store", as: "OndeAnotar.store")
        let before = try snapshot(of: folder)
        let container = try Persistence.makeInMemoryContainer()
        _ = try LegacyStoreImporter.importIfNeeded(from: legacy, into: container.mainContext, defaults: defaults, legacyDefaults: defaults)
        #expect(try snapshot(of: folder) == before)
    }

    @Test("Build 1's data is imported only once")
    func build1ImportRunsOnce() throws {
        let legacy = try copyFixture("Build1-OndeAnotar.store", as: "OndeAnotar.store")
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        #expect(try LegacyStoreImporter.importIfNeeded(from: legacy, into: context, defaults: defaults, legacyDefaults: defaults) != nil)
        #expect(try LegacyStoreImporter.importIfNeeded(from: legacy, into: context, defaults: defaults, legacyDefaults: defaults) == nil)
        #expect(try context.fetchCount(FetchDescriptor<Client>()) == 3)
    }

    @Test("Without a build 1 store nothing happens and nothing is marked as done")
    func missingBuild1StoreIsNotMarkedDone() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let missing = folder.appending(path: "OndeAnotar.store")
        #expect(try LegacyStoreImporter.importIfNeeded(from: missing, into: context, defaults: defaults, legacyDefaults: defaults) == nil)
        #expect(defaults.bool(forKey: LegacyStoreImporter.doneKey) == false)
    }

    @Test("A client typed again in build 2 is not duplicated; someone else with the same number is kept")
    func build1ImportHandlesNumbersAlreadyInUse() throws {
        let legacy = try copyFixture("Build1-OndeAnotar.store", as: "OndeAnotar.store")
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        context.insert(Client(number: 7, name: "  carla e BRUNO mendes "))
        context.insert(Client(number: 8, name: "Outra Pessoa"))
        try context.save()

        let result = try #require(try LegacyStoreImporter.importIfNeeded(
            from: legacy, into: context, defaults: defaults, legacyDefaults: defaults))
        #expect(result.imported == 2)
        #expect(result.alreadyPresent == 1)
        #expect(result.sharedNumbers == [8])
        let names = try context.fetch(FetchDescriptor<Client>()).map(\.name)
        #expect(names.contains("Paulo Lima"))
        #expect(names.contains("Outra Pessoa"))
        #expect(!names.contains("Carla e Bruno Mendes"))
    }

    // MARK: Automatic copies

    @Test("A new build copies every store file before opening it")
    func newBuildCopiesTheStore() throws {
        let store = folder.appending(path: "OndeAnotarStore.store")
        try Data("db".utf8).write(to: store)
        try Data("wal".utf8).write(to: folder.appending(path: "OndeAnotarStore.store-wal"))
        let support = folder.appending(path: ".OndeAnotarStore_SUPPORT/_EXTERNAL_DATA", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        try Data("sheet".utf8).write(to: support.appending(path: "file"))
        let copies = folder.appending(path: "Copies", directoryHint: .isDirectory)

        let copy = try #require(try StoreBackups.backUpIfBuildChanged(stores: [store], build: "3", into: copies, defaults: defaults))
        #expect(try Data(contentsOf: copy.appending(path: "OndeAnotarStore.store")) == Data("db".utf8))
        #expect(try Data(contentsOf: copy.appending(path: "OndeAnotarStore.store-wal")) == Data("wal".utf8))
        #expect(try Data(contentsOf: copy.appending(path: ".OndeAnotarStore_SUPPORT/_EXTERNAL_DATA/file")) == Data("sheet".utf8))
        #expect(copy.lastPathComponent.hasSuffix("antes da build 3"))

        #expect(try StoreBackups.backUpIfBuildChanged(stores: [store], build: "3", into: copies, defaults: defaults) == nil)
        #expect(try StoreBackups.backUpIfBuildChanged(stores: [store], build: "4", into: copies, defaults: defaults,
                                                      now: .now.addingTimeInterval(60)) != nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: copies.path(percentEncoded: false)).count == 2)
        #expect(try Data(contentsOf: store) == Data("db".utf8))
    }

    @Test("Only the newest automatic copies are kept")
    func oldCopiesArePruned() throws {
        for day in 10...21 {
            try FileManager.default.createDirectory(
                at: folder.appending(path: "2026-12-\(day) 10h00m00s antes da build \(day)"), withIntermediateDirectories: true)
        }
        try StoreBackups.prune(folder, keeping: 10)
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)).sorted()
        #expect(left.count == 10)
        #expect(left.first?.hasPrefix("2026-12-12") == true)
    }

    // MARK: Helpers

    private func fixtureURL(_ name: String) throws -> URL {
        let base = (name as NSString).deletingPathExtension
        return try #require(Bundle(for: FixtureBundle.self).url(forResource: base, withExtension: "store"),
                            "Fixture \(name) is missing from the test bundle")
    }

    /// Copies a fixture into the test folder, so the original in the bundle is never opened.
    private func copyFixture(_ name: String, as target: String) throws -> URL {
        let url = folder.appending(path: target)
        try FileManager.default.copyItem(at: fixtureURL(name), to: url)
        return url
    }

    /// Entity hashes Core Data stored in the fixture: what decides whether a store opens.
    private func storedHashes(fixture name: String) throws -> [String: Data] {
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: fixtureURL(name))
        return try #require(metadata[NSStoreModelVersionHashesKey] as? [String: Data])
    }

    private func modelHashes(_ models: [any PersistentModel.Type]) throws -> [String: Data] {
        try #require(NSManagedObjectModel.makeManagedObjectModel(for: models)).entityVersionHashesByName
    }

    private func snapshot(of folder: URL) throws -> [String: Data] {
        var files: [String: Data] = [:]
        let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = enumerator?.nextObject() as? URL {
            if (try url.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
                files[url.lastPathComponent] = try Data(contentsOf: url)
            }
        }
        return files
    }
}

private final class FixtureBundle {}
