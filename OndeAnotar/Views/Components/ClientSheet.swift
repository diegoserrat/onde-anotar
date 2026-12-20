import AppKit
import SwiftData
import SwiftUI

/// Every modal that acts on a client. Screens hold one optional `ClientSheet`
/// and present it with `.clientSheet(_:)`, so each modal is opened the same way
/// from the list, the client file, birthdays or a context menu.
enum ClientSheet: Identifiable {
    case edit(Client)
    case meeting(Client, Meeting? = nil)
    case contact(Client, Contact? = nil)
    case gift(Client, Gift? = nil, occasion: String = "")
    case convert(Client)
    /// A new prospect with `responsible` already chosen.
    case newProspect(responsible: Client)

    var id: String {
        switch self {
        case .convert(let client): "convert-\(client.id)"
        case .newProspect(let responsible): "new-prospect-\(responsible.id)"
        case .edit(let client): "edit-\(client.id)"
        case .meeting(let client, let meeting): "meeting-\(client.id)-\(meeting?.id.uuidString ?? "new")"
        case .contact(let client, let contact): "contact-\(client.id)-\(contact?.id.uuidString ?? "new")"
        case .gift(let client, let gift, _): "gift-\(client.id)-\(gift?.id.uuidString ?? "new")"
        }
    }

    @MainActor @ViewBuilder
    fileprivate var content: some View {
        switch self {
        case .edit(let client):
            ClientFormView(client: client)
        case .meeting(let client, let meeting):
            MeetingFormView(client: client, meeting: meeting)
        case .contact(let client, let contact):
            ContactFormView(client: client, contact: contact)
        case .gift(let client, let gift, let occasion):
            GiftFormView(client: client, gift: gift, initialOccasion: occasion)
        case .convert(let client):
            ConvertProspectView(client: client)
        case .newProspect(let responsible):
            ClientFormView(client: nil, stage: .prospect, responsible: responsible)
        }
    }
}

extension View {
    /// Presents the client modal held in `item`.
    func clientSheet(_ item: Binding<ClientSheet?>) -> some View {
        sheet(item: item) { $0.content }
    }
}

/// Contextual quick actions for a client. Used as the list's right-click menu,
/// in birthdays and in the client file's "More" menu.
struct ClientActions: View {
    let client: Client
    /// Shows "Abrir arquivo do cliente" when given.
    var open: ((Client) -> Void)?
    let present: (ClientSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let open {
            Button(client.isProspect ? "Abrir paquerinha" : "Abrir arquivo do cliente", systemImage: "folder") {
                open(client)
            }
            Divider()
        }
        if client.isProspect {
            Button("Virou cliente!", systemImage: "star") { present(.convert(client)) }
            Divider()
        }
        Button("Registrar contato…", systemImage: "bubble.left.and.bubble.right") { present(.contact(client)) }
        Button("Novo encontro…", systemImage: "person.2") { present(.meeting(client)) }
        Button("Registrar presente…", systemImage: "gift") { present(.gift(client)) }

        if client.whatsappURL != nil || client.emailURL != nil {
            Divider()
            if let url = client.whatsappURL {
                Button("Abrir conversa no WhatsApp", systemImage: "message") { openURL(url) }
                Button("Copiar telefone", systemImage: "doc.on.doc") { copy(client.phone) }
            }
            if let url = client.emailURL {
                Button("Escrever e-mail", systemImage: "envelope") { openURL(url) }
            }
        }

        Divider()
        Button(client.isProspect ? "Editar paquerinha…" : "Editar cliente…", systemImage: "pencil") {
            present(.edit(client))
        }
        Button(client.isArchived ? "Desarquivar" : "Arquivar", systemImage: "archivebox") {
            client.isArchived.toggle()
            try? context.save()
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// Turns a prospect ("paquerinha") into a client. She keeps every contact,
/// meeting and note, and receives the next client number.
struct ConvertProspectView: View {
    let client: Client

    @Environment(\.modelContext) private var context
    @AppStorage(ClientNumbering.storageKey) private var highestIssued = 0
    @State private var number = 0

    private var numberInUse: Bool { ClientNumbering.isInUse(number, excluding: client.id, in: context) }

    var body: some View {
        FormSheet(
            "Virou cliente!",
            subtitle: client.name,
            primary: SheetAction(
                title: "Confirmar",
                isEnabled: number > 0 && !numberInUse,
                help: numberInUse ? "Esse número já é de outro cliente" : nil
            ) {
                ClientNumbering.convert(client, number: number, in: context)
                try? context.save()
            }
        ) {
            Section {
                TextField("Nº do cliente", value: $number, format: .number.grouping(.never))
                if numberInUse {
                    Text("O nº \(String(number)) já é de outro cliente.")
                        .font(.callout)
                        .foregroundStyle(Color.emphasis)
                }
            } footer: {
                Text("\(client.name) sai das Paquerinhas e entra em Clientes. Contatos, encontros e anotações continuam no arquivo.")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { number = ClientNumbering.next(in: context, highestIssued: highestIssued) }
    }
}
