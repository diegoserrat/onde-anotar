import Foundation
import SwiftData
import Testing
@testable import OndeAnotar

@Suite("Lembretes e paquerinhas")
@MainActor
struct RemindersTests {
    let calendar = Calendar.current
    let settings = ReminderSettings(clientIntervalDays: 30, prospectIntervalDays: 7)

    private func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: .now)! }

    private func addContact(_ client: Client, daysAgo n: Int, in context: ModelContext) {
        let contact = Contact()
        context.insert(contact)
        contact.date = daysAgo(n)
        contact.client = client
    }

    @Test func dueAfterTheDefaultIntervalOfEachStage() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let client = Client(number: 1, name: "Cliente")
        let prospect = Client(name: "Paquerinha", stage: .prospect)
        context.insert(client)
        context.insert(prospect)
        addContact(client, daysAgo: 10, in: context)
        addContact(prospect, daysAgo: 10, in: context)

        #expect(!client.isContactDue(settings))
        #expect(client.daysUntilContactDue(settings) == 20)
        #expect(prospect.isContactDue(settings))
        #expect(prospect.daysUntilContactDue(settings) == -3)
    }

    @Test func ownIntervalWinsOverTheDefault() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let client = Client(number: 1, name: "Cliente")
        context.insert(client)
        addContact(client, daysAgo: 10, in: context)
        client.contactIntervalDays = 7
        #expect(client.contactInterval(settings) == 7)
        #expect(client.isContactDue(settings))
    }

    @Test func agreedDateWinsUntilTheNextContact() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let client = Client(number: 1, name: "Cliente")
        context.insert(client)
        let meeting = Meeting()
        context.insert(meeting)
        meeting.date = daysAgo(40)
        meeting.nextContactDate = daysAgo(1)
        meeting.notes = "Encontro"
        meeting.client = client
        #expect(client.isContactDue(settings))
        #expect(calendar.isDate(client.nextContactDue(settings), inSameDayAs: daysAgo(1)))

        addContact(client, daysAgo: 0, in: context)
        #expect(!client.isContactDue(settings))
        #expect(client.daysUntilContactDue(settings) == 30)
    }

    @Test func remindersOffOrArchivedAreNeverDue() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let off = Client(number: 1, name: "Sem lembrete")
        off.remindersEnabled = false
        let archived = Client(number: 2, name: "Arquivado")
        archived.isArchived = true
        context.insert(off)
        context.insert(archived)
        off.createdAt = daysAgo(90)
        archived.createdAt = daysAgo(90)
        #expect(!off.isContactDue(settings))
        #expect(!archived.isContactDue(settings))
        #expect(!AttentionFilter.contactDue.matches(off, settings: settings))
    }

    @Test func newClientWithoutContactCountsFromRegistration() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let client = Client(number: 1, name: "Novo")
        context.insert(client)
        client.createdAt = daysAgo(31)
        #expect(AttentionFilter.contactDue.matches(client, settings: settings))
    }

    @Test func prospectHasNoNumberUntilConverted() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let defaults = try #require(UserDefaults(suiteName: "tests.convert"))
        defaults.removePersistentDomain(forName: "tests.convert")
        context.insert(Client(number: 30, name: "Ana"))
        let prospect = Client(number: 99, name: "Beatriz", stage: .prospect)
        context.insert(prospect)
        #expect(prospect.number == 0)
        #expect(prospect.reference == "Paquerinha · Beatriz")
        #expect(ClientNumbering.next(in: context, highestIssued: 0) == 31)

        let number = ClientNumbering.convert(prospect, in: context, defaults: defaults)
        #expect(number == 31)
        #expect(prospect.stage == .client)
        #expect(prospect.convertedAt != nil)
        #expect(prospect.reference == "Nº 31 · Beatriz")
        #expect(defaults.integer(forKey: ClientNumbering.storageKey) == 31)
    }

    @Test func draftKeepsProspectsWithoutNumber() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        var draft = ClientDraft()
        draft.stage = .prospect
        draft.number = 12
        draft.name = "Marcos"
        draft.contactIntervalDays = 15
        let client = Client()
        context.insert(client)
        draft.apply(to: client, in: context)
        #expect(client.isProspect)
        #expect(client.number == 0)
        #expect(client.contactIntervalDays == 15)
    }

    @Test func backupKeepsStageIntervalAndAgreedDate() throws {
        let sourceContainer = try Persistence.makeInMemoryContainer()
        let source = sourceContainer.mainContext
        let first = Client(name: "Beatriz", stage: .prospect)
        let second = Client(name: "Marcos", stage: .prospect)
        source.insert(first)
        source.insert(second)
        first.contactIntervalDays = 15
        first.remindersEnabled = false
        let meeting = Meeting()
        source.insert(meeting)
        meeting.nextContactDate = calendar.date(byAdding: .day, value: 10, to: .now)
        meeting.client = first
        try source.save()

        let data = try BackupService.export([first, second], highestIssued: 0)
        let targetContainer = try Persistence.makeInMemoryContainer()
        let target = targetContainer.mainContext
        let result = try BackupService.restore(data, into: target)
        #expect(result.imported == 2)
        #expect(result.numberConflicts.isEmpty)

        let restored = try #require(try target.fetch(FetchDescriptor<Client>()).first { $0.id == first.id })
        #expect(restored.isProspect)
        #expect(restored.contactIntervalDays == 15)
        #expect(!restored.remindersEnabled)
        #expect(restored.meetings?.first?.nextContactDate != nil)
    }

    @Test func csvImportsProspectsWithoutNumbers() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let defaults = try #require(UserDefaults(suiteName: "tests.csv.stage"))
        defaults.removePersistentDomain(forName: "tests.csv.stage")
        let csv = "nome;etapa;número\nAna;cliente;5\nBeatriz;Paquerinha;6\nMarcos;lead;\n"
        let result = CSVService.importClients(csv, into: context, highestIssued: 0, defaults: defaults)
        #expect(result.imported == 3)
        #expect(result.prospects == 2)
        let all = try context.fetch(FetchDescriptor<Client>())
        #expect(all.filter(\.isProspect).allSatisfy { $0.number == 0 })
        #expect(all.first { $0.name == "Ana" }?.number == 5)
        #expect(CSVService.stage("Em negociação") == .prospect)
        #expect(CSVService.stage("") == .client)
    }

    @Test func settingsFallBackToDefaults() throws {
        let defaults = try #require(UserDefaults(suiteName: "tests.reminders"))
        defaults.removePersistentDomain(forName: "tests.reminders")
        #expect(ReminderSettings.load(from: defaults) == ReminderSettings())
        defaults.set(15, forKey: ReminderSettings.Keys.prospectIntervalDays)
        #expect(ReminderSettings.load(from: defaults).prospectIntervalDays == 15)
    }

    @Test func followUpChoiceDates() {
        let meetingDate = daysAgo(0)
        #expect(FollowUpChoice.usual.date(after: meetingDate, custom: meetingDate) == nil)
        let inTwoWeeks = FollowUpChoice.days(15).date(after: meetingDate, custom: meetingDate)
        #expect(inTwoWeeks.map { Dates.daysSince(meetingDate, today: $0) } == 15)
        #expect(ContactDueText.describe(daysUntil: -3) == "atrasado há 3 dias")
        #expect(ContactDueText.describe(daysUntil: 0) == "hoje")
        #expect(ReminderInterval.title(30) == "1 mês")
    }
}

/// Build 5: alerts set in Settings. Prospects every 30 days, birthdays one week before.
@Suite("Alert settings")
@MainActor
struct AlertSettingsTests {
    @Test func defaultsAreOneMonthForProspectsAndOneWeekForBirthdays() throws {
        let suite = "tests.alerts.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let settings = ReminderSettings.load(from: defaults)
        #expect(settings.prospectIntervalDays == 30)
        #expect(settings.birthdayLeadDays == 7)
        #expect(settings.birthdayAlertsEnabled)
    }

    @Test func birthdayAlertCanBeOnTheDayOrTurnedOff() throws {
        let suite = "tests.alerts.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.set(0, forKey: ReminderSettings.Keys.birthdayLeadDays)
        var settings = ReminderSettings.load(from: defaults)
        #expect(settings.birthdayLeadDays == 0, "0 (no dia) é uma escolha válida, não volta ao padrão")
        #expect(settings.announcesBirthday(inDays: 0))
        #expect(!settings.announcesBirthday(inDays: 1))

        defaults.set(false, forKey: ReminderSettings.Keys.birthdayAlertsEnabled)
        settings = ReminderSettings.load(from: defaults)
        #expect(!settings.announcesBirthday(inDays: 0))
    }

    @Test func birthdaySoonFollowsTheChosenWindow() throws {
        let container = try Persistence.makeInMemoryContainer()
        let client = Client(number: 1, name: "Fernanda")
        container.mainContext.insert(client)
        client.birthday = Calendar.current.date(byAdding: .day, value: 5, to: .now)

        #expect(client.isBirthdaySoon(ReminderSettings(birthdayLeadDays: 7)))
        #expect(!client.isBirthdaySoon(ReminderSettings(birthdayLeadDays: 3)))
        #expect(!client.isBirthdaySoon(ReminderSettings(birthdayAlertsEnabled: false)))
        #expect(AttentionFilter.birthdaySoon.matches(client, settings: ReminderSettings(birthdayLeadDays: 7)))
        client.isArchived = true
        #expect(!client.isBirthdaySoon(ReminderSettings(birthdayLeadDays: 7)))
    }

    @Test func prospectIsDueAfterAMonthByDefault() throws {
        let container = try Persistence.makeInMemoryContainer()
        let prospect = Client(name: "Bia", stage: .prospect)
        container.mainContext.insert(prospect)
        prospect.createdAt = Calendar.current.date(byAdding: .day, value: -20, to: .now)!
        #expect(!prospect.isContactDue(ReminderSettings()))
        prospect.createdAt = Calendar.current.date(byAdding: .day, value: -31, to: .now)!
        #expect(prospect.isContactDue(ReminderSettings()))
    }

    @Test func birthdayTitles() {
        #expect(BirthdayLead.title(0) == "No dia")
        #expect(BirthdayLead.title(7) == "1 semana antes")
        #expect(BirthdayLead.title(3) == "3 dias antes")
    }
}
