import Foundation
import SwiftData
import Testing
@testable import OndeAnotar

@Suite("CSV")
struct CSVServiceTests {
    @Test func rowsHandleSemicolonsAndQuotes() {
        let rows = CSVService.rows("\u{FEFF}nome;telefone\n\"Silva; Ana\";31999991234\n\n\"Diz \"\"oi\"\"\";\n")
        #expect(rows == [["nome", "telefone"], ["Silva; Ana", "31999991234"], ["Diz \"oi\"", ""]])
    }

    @Test func rowsDetectCommas() {
        #expect(CSVService.rows("nome,uf\nAna,MG") == [["nome", "uf"], ["Ana", "MG"]])
    }

    @Test func kindAndGender() {
        #expect(CSVService.kind("Casal") == .couple)
        #expect(CSVService.kind("autônomo") == .selfEmployed)
        #expect(CSVService.kind("") == .individual)
        #expect(CSVService.gender("F") == .female)
        #expect(CSVService.gender("Não binário") == .nonBinary)
        #expect(CSVService.gender("") == .unspecified)
    }

    @Test @MainActor func importMasksFieldsAndSkipsUsedNumbers() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        context.insert(Client(number: 5, name: "Já existe"))
        let csv = "nº;nome;telefone;e-mail;cep;uf\n5;Repetido;;;;\n;Ana Lima;31999991234;ANA@Exemplo.com;30140071;mg\n"
        let defaults = try #require(UserDefaults(suiteName: "tests.csv"))
        defer { defaults.removePersistentDomain(forName: "tests.csv") }

        let result = CSVService.importClients(csv, into: context, highestIssued: 0, defaults: defaults)

        #expect(result.imported == 1)
        #expect(result.numberConflicts == [5])
        let ana = try #require(try context.fetch(FetchDescriptor<Client>(predicate: #Predicate { $0.name == "Ana Lima" })).first)
        #expect(ana.number == 6)
        #expect(ana.phone == "(31) 99999-1234")
        #expect(ana.email == "ana@exemplo.com")
        #expect(ana.postalCode == "30140-071")
        #expect(ana.stateCode == "MG")
        #expect(defaults.integer(forKey: ClientNumbering.storageKey) == 6)
    }
}

@Suite("Numbering, filters and backup")
@MainActor
struct ModelServicesTests {
    @Test func nextNumberNeverReusesIssuedNumbers() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        context.insert(Client(number: 30, name: "Ana"))
        #expect(ClientNumbering.next(in: context, highestIssued: 0) == 31)
        #expect(ClientNumbering.next(in: context, highestIssued: 40) == 41)
        #expect(ClientNumbering.isInUse(30, excluding: nil, in: context))
        #expect(!ClientNumbering.isInUse(31, excluding: nil, in: context))
    }

    @Test func archivedClientsOnlyShowWithTheirFilter() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        let active = Client(number: 1, name: "Ativa")
        active.stateCode = "MG"
        let archived = Client(number: 2, name: "Arquivada")
        archived.isArchived = true
        context.insert(active)
        context.insert(archived)

        let filters = ClientFilters()
        #expect(filters.includes(active))
        #expect(!filters.includes(archived))

        filters.attention = .archived
        #expect(!filters.includes(active))
        #expect(filters.includes(archived))

        filters.reset()
        filters.stateCode = "SP"
        #expect(!filters.includes(active))
    }

    @Test func backupRoundTrip() throws {
        let sourceContainer = try Persistence.makeInMemoryContainer()
        let source = sourceContainer.mainContext
        let client = Client(number: 30, name: "Ana e Pedro Lima", kind: .couple)
        source.insert(client)
        client.postalCode = "30140-071"
        let meeting = Meeting()
        source.insert(meeting)
        meeting.notes = "Primeiro encontro"
        meeting.client = client
        try source.save()

        let data = try BackupService.export([client], highestIssued: 31)
        let targetContainer = try Persistence.makeInMemoryContainer()
        let target = targetContainer.mainContext
        let result = try BackupService.restore(data, into: target)

        #expect(result.imported == 1)
        #expect(result.highestNumber == 31)
        let restored = try #require(try target.fetch(FetchDescriptor<Client>()).first)
        #expect(restored.id == client.id)
        #expect(restored.kind == .couple)
        #expect(restored.postalCode == "30140-071")
        #expect(restored.meetingCount == 1)

        let again = try BackupService.restore(data, into: target)
        #expect(again.imported == 0)
        #expect(again.alreadyPresent == 1)
    }

    @Test func draftAppliesMaskedFields() throws {
        let container = try Persistence.makeInMemoryContainer()
        let context = container.mainContext
        var draft = ClientDraft()
        draft.number = 7
        draft.name = "  Carla  "
        draft.birthday = "27/01/1985"
        draft.spreadsheetURL = "docs.google.com/spreadsheets/d/x"
        #expect(draft.maskedFieldsAreValid)

        let client = Client()
        context.insert(client)
        draft.apply(to: client, in: context)
        #expect(client.name == "Carla")
        #expect(client.birthday != nil)
        #expect(client.spreadsheetURL == "https://docs.google.com/spreadsheets/d/x")

        draft.birthday = "31/02/1985"
        #expect(!draft.maskedFieldsAreValid)
    }

    @Test func fillFromPostalCodeKeepsTypedComplement() {
        var draft = ClientDraft()
        draft.complement = "Apto 12"
        draft.fill(from: PostalAddress(street: "Rua São Paulo", complement: "", neighborhood: "Centro",
                                       city: "Belo Horizonte", stateCode: "MG"))
        #expect(draft.street == "Rua São Paulo")
        #expect(draft.city == "Belo Horizonte")
        #expect(draft.stateCode == "MG")
        #expect(draft.complement == "Apto 12")
    }
}

@Suite("CEP and links")
struct PostalCodeAndLinkTests {
    @Test func decodesViaCEPAnswer() throws {
        let json = #"{"cep":"30140-071","logradouro":"Rua São Paulo","complemento":"","bairro":"Centro","localidade":"Belo Horizonte","uf":"MG"}"#
        let address = try PostalCodeService.decode(Data(json.utf8))
        #expect(address == PostalAddress(street: "Rua São Paulo", complement: "", neighborhood: "Centro",
                                         city: "Belo Horizonte", stateCode: "MG"))
    }

    @Test(arguments: [#"{"erro": true}"#, #"{"erro": "true"}"#, "not json"])
    func unknownCEPIsNotFound(json: String) {
        #expect(throws: PostalCodeError.notFound) { try PostalCodeService.decode(Data(json.utf8)) }
    }

    @Test func spreadsheetLinks() {
        #expect(SpreadsheetLink.normalized("docs.google.com/x") == "https://docs.google.com/x")
        #expect(SpreadsheetLink.normalized("https://onedrive.live.com/x") == "https://onedrive.live.com/x")
        #expect(SpreadsheetLink.url("isso não é link") == nil)
        #expect(SpreadsheetLink.url("www.dropbox.com/s/planilha.xlsx") != nil)
    }

    @Test func whatsappLinkAddsCountryCode() {
        let client = Client(number: 1, name: "Ana")
        client.phone = "(31) 99999-1234"
        #expect(client.whatsappURL?.absoluteString == "https://wa.me/5531999991234")
        client.phone = "123"
        #expect(client.whatsappURL == nil)
    }
}
