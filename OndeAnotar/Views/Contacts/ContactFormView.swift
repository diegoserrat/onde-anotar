import SwiftData
import SwiftUI

/// Logs a contact outside meetings (WhatsApp, call, e-mail…).
struct ContactFormView: View {
    let client: Client
    let contact: Contact?

    @Environment(\.modelContext) private var context

    @State private var date = Date.now
    @State private var channel: ContactChannel = .whatsapp
    @State private var summary = ""
    @State private var isLoaded = false

    var body: some View {
        FormSheet(
            contact == nil ? "Novo contato" : "Editar contato",
            subtitle: client.reference,
            primary: SheetAction(title: "Salvar", perform: save)
        ) {
            Section {
                DatePicker("Data", selection: $date)
                Picker("Meio", selection: $channel) {
                    ForEach(ContactChannel.manual) { channel in
                        Label(channel.title, systemImage: channel.systemImage).tag(channel)
                    }
                }
                TextField("Resumo", text: $summary, prompt: Text("Ex.: confirmou o próximo encontro"), axis: .vertical)
                    .lineLimit(2...5)
                    .accessibilityIdentifier("contact.summary")
            } footer: {
                Text("Os encontros entram sozinhos no histórico de contatos.")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !isLoaded else { return }
        isLoaded = true
        if let contact {
            date = contact.date
            channel = contact.channel
            summary = contact.summary
        }
    }

    private func save() {
        let target: Contact
        if let contact {
            target = contact
        } else {
            target = Contact()
            context.insert(target)
            target.client = client
        }
        target.date = date
        target.channel = channel
        target.summary = summary.trimmed
        try? context.save()
    }
}
