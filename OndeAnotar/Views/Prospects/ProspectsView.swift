import SwiftData
import SwiftUI

/// Every prospect ("paquerinha"): people who are not clients yet but are on the way.
/// An alert at the top lists those whose contact is due, with quick actions.
struct ProspectsView: View {
    let prospects: [Client]
    let open: (Client) -> Void

    @Environment(AppState.self) private var appState
    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays

    @State private var search = ""
    @State private var showsArchived = false
    @State private var showsOnlyDue = false
    @State private var sortOrder = [KeyPathComparator(\Client.nextContactDueDate)]
    @State private var selection: Client.ID?
    @State private var sheet: ClientSheet?

    private var settings: ReminderSettings {
        ReminderSettings(clientIntervalDays: clientIntervalDays, prospectIntervalDays: prospectIntervalDays)
    }

    private var active: [Client] { prospects.filter { !$0.isArchived } }

    /// Prospects whose contact is due, most overdue first.
    private var due: [Client] {
        active
            .filter { $0.isContactDue(settings) }
            .sorted { $0.daysUntilContactDue(settings) < $1.daysUntilContactDue(settings) }
    }

    /// Prospects from before build 4 that still need a responsible client.
    private var withoutResponsible: [Client] { active.filter(\.needsResponsibleClient) }

    private var rows: [Client] {
        prospects
            .filter { showsArchived ? $0.isArchived : !$0.isArchived }
            .filter { !showsOnlyDue || $0.isContactDue(settings) }
            .filter { $0.matches(search: search) }
            .sorted(using: sortOrder)
    }

    private var subtitle: String {
        var parts = ["\(active.count) paquerinha(s)"]
        if !due.isEmpty { parts.append("\(due.count) na hora de falar") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Group {
            if prospects.isEmpty {
                ContentUnavailableView {
                    Label { Text("Nenhuma paquerinha ainda") } icon: { AnimatedSectionIcon(kind: .prospects, size: 48) }
                } description: {
                    Text("Paquerinha é quem ainda não fechou, mas está a caminho. Cadastre para o app lembrar de falar com ela.")
                } actions: {
                    Button("Nova paquerinha") { appState.newRecord = .prospect }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                VStack(spacing: 0) {
                    if !showsArchived {
                        ProspectAlert(due: due, next: active.min { $0.nextContactDueDate < $1.nextContactDueDate },
                                      settings: settings, showsOnlyDue: $showsOnlyDue,
                                      open: open, present: { sheet = $0 })
                            .padding([.horizontal, .top], 16)
                            .padding(.bottom, 8)
                        if !withoutResponsible.isEmpty {
                            MissingResponsibleBar(prospects: withoutResponsible) { sheet = .edit($0) }
                                .padding(.horizontal, 16)
                                .padding(.bottom, 8)
                        }
                    }
                    table
                }
            }
        }
        .background(Color.appBackground)
        .navigationTitle("Paquerinhas")
        .navigationSubtitle(subtitle)
        .searchable(text: $search, placement: .toolbar, prompt: "Nome ou telefone")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Toggle(isOn: $showsArchived) {
                    Label("Arquivadas", systemImage: "archivebox")
                }
                .help("Mostrar as paquerinhas arquivadas")
                AppearanceToggleButton()
                Button("Nova paquerinha", systemImage: "plus") { appState.newRecord = .prospect }
                    .help("Nova paquerinha (⇧⌘N)")
            }
        }
        .clientSheet($sheet)
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Nome", value: \.name) { NameCell(client: $0) }
                .width(min: 200, ideal: 260)
            TableColumn("Responsável", value: \.responsibleName) { client in
                if let responsible = client.responsibleClient {
                    Text(responsible.reference).lineLimit(1)
                } else {
                    Text("Escolher…").foregroundStyle(Color.emphasis)
                }
            }
            .width(min: 140, ideal: 200)
            TableColumn("Próximo contato", value: \.nextContactDueDate) { client in
                NextContactCell(client: client, settings: settings)
            }
            .width(min: 140, ideal: 170)
            TableColumn("Último contato", value: \.lastContactDate) { LastContactCell(client: $0) }
                .width(min: 130, ideal: 160)
            TableColumn("Falar a cada") { client in
                Text(client.remindersEnabled ? ReminderInterval.title(client.contactInterval(settings)) : "Sem lembrete")
                    .foregroundStyle(client.contactIntervalDays > 0 ? Color.primary : Color.secondary)
            }
            .width(min: 90, ideal: 100)
            TableColumn("Contato", value: \.phone) { ContactCell(client: $0) }
                .width(min: 150, ideal: 200)
            TableColumn("Desde", value: \.createdAt) { Text(Dates.short($0.createdAt)) }
                .width(min: 80, ideal: 90)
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
                if !search.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else if showsArchived {
                    ContentUnavailableView("Nenhuma paquerinha arquivada", systemImage: "archivebox")
                } else {
                    ContentUnavailableView("Ninguém na hora de falar", systemImage: "checkmark.circle")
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
        return prospects.first { $0.id == id }
    }
}

/// The alert at the top of the Paquerinhas screen.
private struct ProspectAlert: View {
    let due: [Client]
    /// The next prospect to talk to, shown when nobody is due.
    let next: Client?
    let settings: ReminderSettings
    @Binding var showsOnlyDue: Bool
    let open: (Client) -> Void
    let present: (ClientSheet) -> Void

    @Environment(\.openURL) private var openURL

    private static let visibleLimit = 4

    var body: some View {
        if due.isEmpty {
            allSet
        } else {
            alert
        }
    }

    private var alert: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(due.count == 1 ? "Hora de falar com 1 paquerinha" : "Hora de falar com \(due.count) paquerinhas",
                      systemImage: "bell.badge.fill")
                    .font(.headline)
                    .foregroundStyle(Color.emphasis)
                Spacer()
                Toggle("Mostrar só essas", isOn: $showsOnlyDue)
                    .toggleStyle(.checkbox)
            }
            VStack(spacing: 0) {
                ForEach(due.prefix(Self.visibleLimit)) { client in
                    if client.id != due.first?.id { Divider() }
                    row(client)
                }
            }
            if due.count > Self.visibleLimit {
                Button("E mais \(due.count - Self.visibleLimit). Mostrar todas na lista") { showsOnlyDue = true }
                    .buttonStyle(.link)
            }
        }
        .padding(14)
        .background(Color.emphasis.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.emphasis.opacity(0.35)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("prospectAlert")
    }

    private func row(_ client: Client) -> some View {
        HStack(spacing: 12) {
            Button { open(client) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(client.name).fontWeight(.semibold)
                    Text(lastContactText(client)).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text(ContactDueText.describe(daysUntil: client.daysUntilContactDue(settings)))
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.emphasis)
            if let url = client.whatsappURL {
                Button("WhatsApp", systemImage: "message") { openURL(url) }
                    .help("Abrir conversa no WhatsApp")
            }
            Button("Registrar contato") { present(.contact(client)) }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("prospectAlert.logContact")
        }
        .controlSize(.small)
        .padding(.vertical, 6)
    }

    private func lastContactText(_ client: Client) -> String {
        guard let last = client.lastContact else { return "Sem contato desde o cadastro, em \(Dates.short(client.createdAt))" }
        if last.followUp != nil { return "Combinado no \(last.summary.lowercased())" }
        return "Último contato: \(last.channel.title), \(Dates.relativePast(last.date))"
    }

    @ViewBuilder
    private var allSet: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            if let next {
                Text("Tudo em dia. Próximo contato: \(next.name), \(ContactDueText.describe(daysUntil: next.daysUntilContactDue(settings))).")
            } else {
                Text("Tudo em dia.")
            }
            Spacer()
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prospectsAllSet")
    }
}

/// "12/01 · em 5 dias", highlighted when due.
struct NextContactCell: View {
    let client: Client
    let settings: ReminderSettings

    var body: some View {
        if client.remindersEnabled {
            let days = client.daysUntilContactDue(settings)
            VStack(alignment: .leading, spacing: 1) {
                Text(Dates.short(client.nextContactDue(settings)))
                    .fontWeight(.semibold)
                    .foregroundStyle(days <= 0 ? Color.emphasis : Color.primary)
                Text(ContactDueText.describe(daysUntil: days))
                    .font(.caption)
                    .foregroundStyle(days <= 0 ? Color.emphasis : Color.secondary)
            }
        } else {
            Text("—").foregroundStyle(.secondary)
        }
    }
}

/// Lists the prospects that have no responsible client yet (registered before build 4).
private struct MissingResponsibleBar: View {
    let prospects: [Client]
    let choose: (Client) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color.emphasis)
            VStack(alignment: .leading, spacing: 6) {
                Text(prospects.count == 1
                     ? "1 paquerinha sem cliente responsável"
                     : "\(prospects.count) paquerinhas sem cliente responsável")
                    .font(.headline)
                HStack(spacing: 8) {
                    ForEach(prospects.prefix(6)) { prospect in
                        Button(prospect.name) { choose(prospect) }
                            .help("Escolher o cliente responsável por \(prospect.name)")
                    }
                    if prospects.count > 6 { Text("e mais \(prospects.count - 6)").foregroundStyle(.secondary) }
                }
            }
            Spacer()
        }
        .padding(12)
        .background(Color.emphasis.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("prospects.missingResponsible")
    }
}
