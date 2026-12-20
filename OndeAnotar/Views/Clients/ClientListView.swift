import SwiftData
import SwiftUI

/// Home screen: the client list. A click opens the client file; a right-click
/// offers quick actions (contact, meeting, gift, WhatsApp…).
struct ClientListView: View {
    let clients: [Client]
    var filters: ClientFilters
    let open: (Client) -> Void

    @Environment(AppState.self) private var appState
    @State private var search = ""
    @State private var sortOrder = [KeyPathComparator(\Client.number, order: .reverse)]
    @State private var selection: Client.ID?
    @State private var sheet: ClientSheet?

    private var rows: [Client] {
        clients
            .filter { filters.includes($0) && $0.matches(search: search) }
            .sorted(using: sortOrder)
    }

    private var subtitle: String {
        var parts = ["\(rows.count) cliente(s)"]
        if let state = filters.stateCode { parts.append(state) }
        if let kind = filters.kind { parts.append(kind.title) }
        if let attention = filters.attention { parts.append(attention.title) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Group {
            if clients.isEmpty {
                ContentUnavailableView {
                    Label("Nenhum cliente ainda", systemImage: "person.crop.rectangle.stack")
                } description: {
                    Text("Cadastre o primeiro cliente ou importe a lista atual de uma planilha CSV em Ajustes (⌘,).")
                } actions: {
                    Button("Novo cliente") { appState.newRecord = .client }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                table
            }
        }
        .background(Color.appBackground)
        .navigationTitle("Clientes")
        .navigationSubtitle(subtitle)
        .searchable(text: $search, placement: .toolbar, prompt: "Nome, telefone ou nº")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                AppearanceToggleButton()
                Button("Novo cliente", systemImage: "plus") { appState.newRecord = .client }
                    .help("Novo cliente (⌘N)")
            }
        }
        .clientSheet($sheet)
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Nome", value: \.name) { NameCell(client: $0) }
                .width(min: 200, ideal: 260)
            TableColumn("Último contato", value: \.lastContactDate) { LastContactCell(client: $0) }
                .width(min: 130, ideal: 160)
            TableColumn("Aniversário", value: \.daysUntilBirthday) { client in
                Text(client.birthdayText.isEmpty ? "—" : client.birthdayText)
                    .foregroundStyle(client.daysUntilBirthday <= 7 ? Color.emphasis : Color.primary)
            }
            .width(min: 80, ideal: 100)
            TableColumn("UF", value: \.stateCode)
                .width(min: 32, ideal: 40, max: 60)
            TableColumn("Tipo", value: \.kindTitle) { Tag(text: $0.kind.title) }
                .width(min: 80, ideal: 90)
            TableColumn("Contato", value: \.phone) { ContactCell(client: $0) }
                .width(min: 150, ideal: 200)
            TableColumn("Encontros", value: \.meetingCount) { client in
                Text("\(client.meetingCount)").monospacedDigit().fontWeight(.semibold)
            }
            .width(min: 60, ideal: 70)
            TableColumn("") { _ in DisclosureIndicator() }
                .width(14)
        }
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: Client.ID.self) { ids in
            if let client = client(for: ids) {
                ClientActions(client: client, open: open) { sheet = $0 }
            }
        } primaryAction: { ids in
            if let client = client(for: ids) { open(client) }
        }
        .overlay {
            if rows.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("Nenhum cliente com esses filtros", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
        .onChange(of: selection) { _, newValue in
            guard let client = client(for: Set([newValue].compactMap { $0 })) else { return }
            selection = nil
            open(client)
        }
    }

    private func client(for ids: Set<Client.ID>) -> Client? {
        guard let id = ids.first else { return nil }
        return clients.first { $0.id == id }
    }
}

struct NameCell: View {
    let client: Client

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if client.isProspect {
                    Image(systemName: "sparkles").accessibilityHidden(true)
                } else {
                    Text(verbatim: "\(client.number)").font(.brand(14))
                }
            }
            .foregroundStyle(Color.brand)
            .frame(minWidth: 26, alignment: .trailing)
            Text(client.name).fontWeight(.semibold)
            if client.isArchived {
                Tag(text: "Arquivado", color: .secondary)
            } else if !client.isProspect, client.isContactDue(.load()) {
                Tag(text: "Hora de falar", color: .emphasis)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(client.isProspect ? "Paquerinha \(client.name)" : "Cliente \(client.number), \(client.name)")
    }
}

struct LastContactCell: View {
    let client: Client

    var body: some View {
        if let last = client.lastContact {
            VStack(alignment: .leading, spacing: 1) {
                Text(Dates.short(last.date)).fontWeight(.semibold).foregroundStyle(Color.emphasis)
                Text("\(last.channel.title) · \(Dates.relativePast(last.date))").font(.caption).foregroundStyle(.secondary)
            }
        } else {
            Text("Nenhum").foregroundStyle(.secondary)
        }
    }
}

struct ContactCell: View {
    let client: Client

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(client.phone.isEmpty ? "—" : client.phone)
            if !client.email.isEmpty {
                Text(client.email).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
