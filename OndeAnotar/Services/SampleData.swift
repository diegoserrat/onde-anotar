#if DEBUG
import Foundation
import SwiftData

/// Made-up clients, only in Debug builds. Useful for testing and for App Store
/// screenshots without exposing real clients.
enum SampleData {
    private struct Seed {
        var number: Int
        var name: String
        var kind: ClientKind
        var stateCode: String
        var city: String
        var gender: Gender
        var birthday: Date?
        var hasSpreadsheet = true
        var origin = ""
        var meetings: [(daysAgo: Int, notes: String)] = []
        var contacts: [(daysAgo: Int, channel: ContactChannel, summary: String)] = []
        var gifts: [(daysAgo: Int, title: String, occasion: String)] = []
    }

    @MainActor
    static func insert(into context: ModelContext) {
        let calendar = Calendar.current
        func day(_ d: Int, _ m: Int, _ y: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
        }
        func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: .now)! }
        // Inside the default birthday alert (1 week before).
        let inThreeDays = calendar.date(byAdding: .day, value: 3, to: .now)!

        let seeds: [Seed] = [
            Seed(number: 31, name: "Fernanda Castro", kind: .individual, stateCode: "MG", city: "Belo Horizonte",
                 gender: .female, birthday: inThreeDays, hasSpreadsheet: false, origin: "Instagram",
                 contacts: [(3, .whatsapp, "Confirmou o primeiro encontro")]),
            Seed(number: 30, name: "Ana e Pedro Lima", kind: .couple, stateCode: "MG", city: "Belo Horizonte",
                 gender: .unspecified, birthday: nil, origin: "Indicação",
                 meetings: [
                    (8, "Revisamos a divisão das contas da casa. Meta de reserva: 6 meses de custo."),
                    (22, "Mapeamos as dívidas: cartão e consignado. Plano para quitar o cartão até março."),
                    (36, "Levantamento de gastos de três meses."),
                    (50, "Primeiro encontro: sonhos do casal, filho em 2028, apartamento próprio."),
                 ],
                 contacts: [(15, .whatsapp, "Mandaram os extratos de novembro")],
                 gifts: [(5, "Livro sobre finanças do casal", "Fim de ano")]),
            Seed(number: 29, name: "Carla Mendes", kind: .selfEmployed, stateCode: "SP", city: "São Paulo",
                 gender: .female, birthday: day(27, 1, 1985), origin: "Indicação",
                 meetings: [
                    (29, "Precificação do ateliê: custo da hora e ponto de equilíbrio."),
                    (43, "Separar conta PF e PJ; pró-labore fixo."),
                    (57, "Primeiro encontro."),
                 ],
                 contacts: [(20, .email, "Enviou a tabela de preços nova")],
                 gifts: [(57, "Caderno de anotações", "Boas-vindas")]),
            Seed(number: 27, name: "Juliana Rocha", kind: .individual, stateCode: "MG", city: "Contagem",
                 gender: .female, birthday: day(5, 6, 1992), origin: "Site",
                 meetings: [(93, "Encontro final: revisão do plano."), (107, "Aposentadoria."), (121, "Primeiro encontro.")],
                 contacts: [(79, .whatsapp, "Mensagem de acompanhamento")],
                 gifts: [(93, "Kit café", "Fim do plano")]),
            Seed(number: 26, name: "Rafael Souza", kind: .selfEmployed, stateCode: "RJ", city: "Rio de Janeiro",
                 gender: .male, birthday: day(30, 11, 1987), hasSpreadsheet: false, origin: "Instagram",
                 meetings: [(163, "Encontro final."), (177, "Faturamento sazonal."), (191, "Primeiro encontro.")],
                 contacts: [(128, .call, "Pediu indicação de contador")]),
        ]

        var byNumber: [Int: Client] = [:]
        for seed in seeds {
            let client = Client(number: seed.number, name: seed.name, kind: seed.kind)
            context.insert(client)
            byNumber[seed.number] = client
            client.origin = seed.origin
            client.stateCode = seed.stateCode
            client.city = seed.city
            client.gender = seed.gender
            client.birthday = seed.birthday
            client.phone = InputMask.phone.apply("319555501\(seed.number)")
            client.email = seed.name.lowercased().split(separator: " ").first.map { "\($0)@exemplo.com" } ?? ""
            client.postalCode = "30140-071"
            client.street = "Rua de Exemplo"
            client.streetNumber = String(seed.number * 10)
            client.neighborhood = "Centro"
            if seed.hasSpreadsheet {
                client.spreadsheetURL = "https://docs.google.com/spreadsheets/d/exemplo-\(seed.number)"
                client.spreadsheetName = "Planilha \(seed.name)"
            }
            for (i, m) in seed.meetings.enumerated() {
                let meeting = Meeting()
                context.insert(meeting)
                meeting.number = seed.meetings.count - i
                meeting.date = daysAgo(m.daysAgo)
                meeting.notes = m.notes
                meeting.client = client
            }
            for k in seed.contacts {
                let contact = Contact()
                context.insert(contact)
                contact.date = daysAgo(k.daysAgo)
                contact.channel = k.channel
                contact.summary = k.summary
                contact.client = client
            }
            for g in seed.gifts {
                let gift = Gift()
                context.insert(gift)
                gift.date = daysAgo(g.daysAgo)
                gift.title = g.title
                gift.occasion = g.occasion
                gift.client = client
            }
            if seed.kind == .couple {
                for (i, personName) in seed.name.components(separatedBy: " e ").enumerated() {
                    let person = Person(name: personName, position: i)
                    context.insert(person)
                    person.gender = i == 0 ? .female : .male
                    person.birthday = i == 0 ? day(2, 3, 1990) : day(19, 8, 1988)
                    person.client = client
                }
            }
        }
        insertProspects(into: context, clients: byNumber, daysAgo: daysAgo)
        try? context.save()
    }

    /// Three prospects: one already due, one with a date agreed in a meeting, one brand new.
    /// Marcos has no responsible client, like a prospect registered before build 4.
    @MainActor
    private static func insertProspects(into context: ModelContext, clients: [Int: Client], daysAgo: (Int) -> Date) {
        let calendar = Calendar.current

        let due = Client(name: "Beatriz Nogueira", kind: .individual, stage: .prospect)
        context.insert(due)
        due.stateCode = "MG"
        due.city = "Nova Lima"
        due.gender = .female
        due.phone = InputMask.phone.apply("31955550140")
        due.createdAt = daysAgo(50)
        due.notes = "Indicação da Carla. Quer organizar as contas antes do casamento."
        due.origin = "Indicação"
        due.responsibleClient = clients[29]
        let message = Contact()
        context.insert(message)
        // Past the default of 30 days for prospects, so she is due.
        message.date = daysAgo(35)
        message.channel = .whatsapp
        message.summary = "Mandei a apresentação da consultoria"
        message.client = due

        let agreed = Client(name: "Thiago e Lara Pires", kind: .couple, stage: .prospect)
        context.insert(agreed)
        agreed.stateCode = "SP"
        agreed.city = "Campinas"
        agreed.phone = InputMask.phone.apply("19955550141")
        agreed.createdAt = daysAgo(12)
        agreed.origin = "Instagram"
        agreed.responsibleClient = clients[30]
        let chat = Meeting()
        context.insert(chat)
        chat.number = 1
        chat.date = daysAgo(4)
        chat.notes = "Conversa de apresentação. Vão decidir depois das férias."
        chat.nextContactDate = calendar.date(byAdding: .day, value: 10, to: .now)
        chat.client = agreed

        let fresh = Client(name: "Marcos Vieira", kind: .selfEmployed, stage: .prospect)
        context.insert(fresh)
        fresh.stateCode = "RJ"
        fresh.city = "Niterói"
        fresh.gender = .male
        fresh.contactIntervalDays = 15
        fresh.createdAt = daysAgo(2)
    }
}
#endif
