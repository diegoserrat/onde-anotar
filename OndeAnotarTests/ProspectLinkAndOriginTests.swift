import Foundation
import SwiftData
import Testing
@testable import OndeAnotar

/// Build 4: every prospect has a responsible client, "De onde veio" is written one way,
/// and birthdays are day and month only.
@Suite("Responsible client, origin and birthday")
@MainActor
struct ProspectLinkAndOriginTests {
    // MARK: Responsible client

    @Test func prospectNeedsAResponsibleClientToBeSaved() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let ana = Client(number: 30, name: "Ana e Pedro Lima")
        context.insert(ana)

        var draft = ClientDraft()
        draft.stage = .prospect
        draft.name = "Beatriz"
        #expect(!draft.responsibleClientIsValid)
        draft.responsibleClient = ana
        #expect(draft.responsibleClientIsValid)

        let prospect = Client()
        context.insert(prospect)
        draft.apply(to: prospect, in: context)
        try context.save()
        #expect(prospect.responsibleClient?.id == ana.id)
        #expect(ana.currentProspects.map(\.name) == ["Beatriz"])
        #expect(!prospect.needsResponsibleClient)
    }

    @Test func clientsDoNotNeedAResponsibleClient() {
        var draft = ClientDraft()
        draft.stage = .client
        #expect(draft.responsibleClientIsValid)
    }

    @Test func convertedProspectKeepsTheLinkButLeavesTheList() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let ana = Client(number: 30, name: "Ana")
        let bia = Client(name: "Bia", stage: .prospect)
        context.insert(ana)
        context.insert(bia)
        bia.responsibleClient = ana
        let defaults = try #require(UserDefaults(suiteName: "ProspectLink-\(UUID().uuidString)"))

        ClientNumbering.convert(bia, in: context, defaults: defaults)
        try context.save()
        #expect(bia.responsibleClient?.id == ana.id)
        #expect(ana.currentProspects.isEmpty)
    }

    @Test func editingAConvertedClientKeepsWhoWasResponsible() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let ana = Client(number: 30, name: "Ana")
        let bia = Client(number: 31, name: "Bia")
        context.insert(ana)
        context.insert(bia)
        bia.responsibleClient = ana

        var draft = ClientDraft(client: bia)
        draft.notes = "Fechou"
        draft.apply(to: bia, in: context)
        #expect(bia.responsibleClient?.id == ana.id)
    }

    // MARK: Origin

    @Test func originReusesTheSpellingAlreadySaved() {
        let existing = ["Indicação", "Instagram"]
        #expect(ClientOrigins.canonical("  instagram ", among: existing) == "Instagram")
        #expect(ClientOrigins.canonical("indicacao", among: existing) == "Indicação")
        #expect(ClientOrigins.canonical("Site  da   Marina", among: existing) == "Site da Marina")
        #expect(ClientOrigins.canonical("", among: existing) == "")
    }

    @Test func originListHasNoRepeats() {
        #expect(ClientOrigins.unique(["Site", "Instagram", "instagram", "", " Indicação", "indicacao"])
                == ["Indicação", "Instagram", "Site"])
    }

    @Test func savingAClientUsesTheExistingOrigin() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let first = Client(number: 1, name: "Primeira")
        context.insert(first)
        first.origin = "Instagram"

        var draft = ClientDraft()
        draft.number = 2
        draft.name = "Segunda"
        draft.origin = "INSTAGRAM "
        let second = Client()
        context.insert(second)
        draft.apply(to: second, in: context, origins: ClientOrigins.all(in: context))
        #expect(second.origin == "Instagram")
        #expect(ClientOrigins.all(in: context) == ["Instagram"])
    }

    // MARK: Birthday

    @Test func birthdayIsTypedAsDayAndMonth() {
        #expect(InputMask.birthday.apply("1910") == "19/10")
        #expect(InputMask.birthday.apply("19101989") == "19/10")
        #expect(InputMask.birthday.apply("19") == "19")
        #expect(InputMask.birthday.isComplete("29/02"))
        #expect(!InputMask.birthday.isComplete("31/02"))
        #expect(!InputMask.birthday.isComplete("19/13"))
        #expect(!InputMask.birthday.isComplete("19/10/1989"))
    }

    @Test func birthdayKeepsAYearSavedBefore() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        let saved = try #require(calendar.date(from: DateComponents(year: 1989, month: 10, day: 19, hour: 12)))

        #expect(Dates.typedBirthday(saved, calendar: calendar) == "19/10")
        // Same day and month: the old date, with its year, stays as it was.
        #expect(Dates.parseBirthday("19/10", keeping: saved, calendar: calendar) == saved)
        // A new day: saved with the reference year.
        let changed = try #require(Dates.parseBirthday("20/10", keeping: saved, calendar: calendar))
        #expect(calendar.dateComponents([.year, .month, .day], from: changed)
                == DateComponents(year: Dates.birthdayYear, month: 10, day: 20))
    }

    @Test func editingSomethingElseDoesNotLoseTheBirthdayYear() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let client = Client(number: 5, name: "Carla")
        context.insert(client)
        let saved = try #require(Calendar.current.date(from: DateComponents(year: 1985, month: 1, day: 27, hour: 12)))
        client.birthday = saved

        var draft = ClientDraft(client: client)
        #expect(draft.birthday == "27/01")
        draft.phone = "(31) 99999-8888"
        draft.apply(to: client, in: context)
        #expect(client.birthday == saved)
    }

    // MARK: Backup and CSV

    @Test func backupKeepsResponsibleClientAndOrigin() throws {
        let source = try Persistence.makeInMemoryContainer()
        let ana = Client(number: 30, name: "Ana")
        let bia = Client(name: "Bia", stage: .prospect)
        source.mainContext.insert(ana)
        source.mainContext.insert(bia)
        // The prospect comes before its responsible client in the file on purpose.
        bia.responsibleClient = ana
        bia.origin = "Instagram"
        let data = try BackupService.export([bia, ana], highestIssued: 30)

        let target = try Persistence.makeInMemoryContainer()
        let result = try BackupService.restore(data, into: target.mainContext)
        #expect(result.imported == 2)
        let restored = try target.mainContext.fetch(FetchDescriptor<Client>())
        let prospect = try #require(restored.first { $0.name == "Bia" })
        #expect(prospect.origin == "Instagram")
        #expect(prospect.responsibleClient?.name == "Ana")
    }

    @Test func prospectOriginIsAReferralByItsResponsibleClient() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let carla = Client(number: 29, name: "Carla Mendes")
        context.insert(carla)
        carla.origin = "Instagram"

        var draft = ClientDraft()
        draft.stage = .prospect
        draft.name = "Bia"
        draft.responsibleClient = carla
        let prospect = Client()
        context.insert(prospect)
        draft.apply(to: prospect, in: context, origins: ["indicacao", "Instagram"])
        #expect(prospect.origin == "indicacao", "Reusa a grafia que já existe")
        #expect(prospect.cameByReferral)
        #expect(prospect.originDescription == "Indicação · Nº 29 · Carla Mendes")

        // A client keeps what was typed, and an empty origin stays empty.
        #expect(ClientOrigins.toSave("", stage: .client, among: []) == "")
        #expect(ClientOrigins.toSave(" instagram ", stage: .client, among: ["Instagram"]) == "Instagram")
        // A prospect saved before this rule keeps its origin.
        #expect(ClientOrigins.toSave("Instagram", stage: .prospect, among: []) == "Instagram")
        #expect(ClientOrigins.toSave("", stage: .prospect, among: []) == "Indicação")

        // Once converted, the file still says who referred, unless another origin was written.
        prospect.stage = .client
        prospect.number = 31
        #expect(prospect.originDescription == "Indicação · Nº 29 · Carla Mendes")
        prospect.origin = "Site"
        #expect(!prospect.cameByReferral)
        #expect(prospect.originDescription == "Site")
        #expect(carla.originDescription == "Instagram")
    }

    @Test func csvLinksResponsibleByNumberOrNameAndTidiesOrigin() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let ana = Client(number: 30, name: "Ana e Pedro Lima")
        context.insert(ana)
        ana.origin = "Indicação"
        let defaults = try #require(UserDefaults(suiteName: "CSV-\(UUID().uuidString)"))
        let csv = """
        nome;etapa;cliente responsável;de onde veio
        Bia;paquerinha;30;indicacao
        Caio;paquerinha;Nº 31 · Júlia;Instagram
        Duda;paquerinha;ana e pedro lima;
        Eva;paquerinha;Ninguém;instagram
        Júlia;cliente;;
        """
        let result = CSVService.importClients(csv, into: context, highestIssued: 30, defaults: defaults)
        #expect(result.prospects == 4)
        #expect(result.prospectsWithoutResponsible == 1)

        let all = try context.fetch(FetchDescriptor<Client>())
        func client(_ name: String) throws -> Client { try #require(all.first { $0.name == name }) }
        #expect(try client("Bia").responsibleClient?.id == ana.id)
        #expect(try client("Bia").origin == "Indicação")
        #expect(try client("Caio").responsibleClient?.name == "Júlia")
        #expect(try client("Duda").responsibleClient?.id == ana.id)
        #expect(try client("Duda").origin == "Indicação", "Paquerinha com responsável vem por indicação dele")
        #expect(try client("Eva").needsResponsibleClient)
        #expect(try client("Eva").origin == "Instagram")
    }
}
