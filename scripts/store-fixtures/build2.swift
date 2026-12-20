// Fills a store with the exact models that build 2 shipped (compiled from git, commit 6aa5038).
// Used only by scripts/make-store-fixtures.sh.
import Foundation
import SwiftData

let url = URL(fileURLWithPath: CommandLine.arguments[1])
let schema = Schema([Client.self, Person.self, Meeting.self, Contact.self, Gift.self])
let container = try ModelContainer(for: schema, configurations: ModelConfiguration("OndeAnotarStore", schema: schema, url: url, cloudKitDatabase: .none))
let context = ModelContext(container)

let client = Client(number: 30, name: "Fixture Cliente", kind: .couple)
context.insert(client)
client.id = UUID(uuidString: "B2000000-0000-0000-0000-000000000030")!
client.genderRaw = Gender.female.rawValue
client.birthday = Date(timeIntervalSince1970: 479_433_600)
client.phone = "(31) 99999-8888"
client.email = "fixture@exemplo.com"
client.postalCode = "30130-000"
client.street = "Avenida Afonso Pena"
client.streetNumber = "1000"
client.complement = "Sala 2"
client.neighborhood = "Centro"
client.city = "Belo Horizonte"
client.stateCode = "MG"
client.notes = "Cliente do build 2"
client.contactIntervalDays = 15
client.remindersEnabled = false
client.convertedAt = Date(timeIntervalSince1970: 1_793_491_200)
client.spreadsheetURL = "https://docs.google.com/spreadsheets/d/xyz"
client.spreadsheetFile = Data("planilha".utf8)
client.spreadsheetFileName = "fixture.xlsx"

let person = Person(name: "Fernanda", position: 0); context.insert(person)
person.gender = .female; person.client = client

let meeting = Meeting(); context.insert(meeting)
meeting.number = 1; meeting.notes = "Primeiro encontro"
meeting.nextContactDate = Date(timeIntervalSince1970: 1_796_000_000); meeting.client = client

let contact = Contact(); context.insert(contact)
contact.channel = .call; contact.summary = "Ligação de follow-up"; contact.client = client

let gift = Gift(); context.insert(gift)
gift.title = "Livro"; gift.occasion = "Aniversário"; gift.value = 80; gift.client = client

let prospect = Client(name: "Fixture Paquerinha", stage: .prospect)
context.insert(prospect)
prospect.contactIntervalDays = 7

try context.save()
print("build 2 store written to \(url.path)")
