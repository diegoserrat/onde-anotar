import SwiftData
import SwiftUI

enum SidebarSection: Hashable {
    case clients, prospects, birthdays, gifts
}

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \Client.number, order: .reverse) private var clients: [Client]
    @State private var section: SidebarSection? = .clients
    @State private var filters = ClientFilters()
    @State private var path: [UUID] = []

    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    private var settings: ReminderSettings {
        ReminderSettings(clientIntervalDays: clientIntervalDays, prospectIntervalDays: prospectIntervalDays)
    }

    private var customers: [Client] { clients.filter { !$0.isProspect } }
    private var prospects: [Client] { clients.filter(\.isProspect) }

    /// Picking a section in the sidebar closes any open client; changing it in code doesn't.
    private var sectionSelection: Binding<SidebarSection?> {
        Binding(get: { section }, set: { section = $0; path = [] })
    }

    var body: some View {
        @Bindable var appState = appState
        NavigationSplitView {
            Sidebar(section: sectionSelection, filters: filters, clients: customers,
                    prospectCount: prospects.filter { !$0.isArchived }.count,
                    dueProspectCount: prospects.filter { $0.isContactDue(settings) }.count,
                    settings: settings) {
                section = .clients
                path = []
            }
            .navigationSplitViewColumnWidth(min: 230, ideal: 260, max: 340)
        } detail: {
            NavigationStack(path: $path) {
                Group {
                    switch section ?? .clients {
                    case .clients:
                        ClientListView(clients: customers, filters: filters, open: open)
                    case .prospects:
                        ProspectsView(prospects: prospects, open: open)
                    case .birthdays:
                        BirthdaysView(clients: clients, open: open)
                    case .gifts:
                        GiftsView(open: open)
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    if let client = clients.first(where: { $0.id == id }) {
                        ClientDetailView(client: client)
                    } else {
                        ContentUnavailableView("Cliente não encontrado", systemImage: "person.crop.circle.badge.questionmark")
                    }
                }
            }
        }
        #if DEBUG
        .onAppear {
            // Testing and screenshots: -open 30 opens client nº 30.
            let arguments = CommandLine.arguments
            if let i = arguments.firstIndex(of: "-open"), i + 1 < arguments.count, let number = Int(arguments[i + 1]),
               let client = clients.first(where: { $0.number == number }) {
                path = [client.id]
            }
        }
        #endif
        .appliesAppAppearance(appearance)
        .sheet(item: $appState.newRecord) { stage in
            ClientFormView(client: nil, stage: stage) { created in
                section = created.isProspect ? .prospects : .clients
                path = [created.id]
            }
        }
        .alert(
            appState.notice?.title ?? "",
            isPresented: Binding(get: { appState.notice != nil }, set: { if !$0 { appState.notice = nil } }),
            presenting: appState.notice
        ) { _ in
            Button("OK") { appState.notice = nil }
        } message: { notice in
            Text(notice.message)
        }
    }

    private func open(_ client: Client) {
        path.append(client.id)
    }
}

struct Sidebar: View {
    @Binding var section: SidebarSection?
    var filters: ClientFilters
    /// Clients only; prospects have their own screen.
    let clients: [Client]
    let prospectCount: Int
    let dueProspectCount: Int
    let settings: ReminderSettings
    var onFilter: () -> Void

    // Filter groups start collapsed and remember how Marina left them.
    @AppStorage("filters.state.expanded") private var isStateExpanded = false
    @AppStorage("filters.kind.expanded") private var isKindExpanded = false
    @AppStorage("filters.attention.expanded") private var isAttentionExpanded = false

    private var active: [Client] { clients.filter { !$0.isArchived } }

    private var topStates: [(code: String, count: Int)] {
        var counts: [String: Int] = [:]
        for client in active where !client.stateCode.isEmpty {
            counts[client.stateCode, default: 0] += 1
        }
        let list: [(code: String, count: Int)] = counts.map { (code: $0.key, count: $0.value) }
        let sorted = list.sorted { a, b in
            if a.count != b.count { return a.count > b.count }
            return a.code < b.code
        }
        return Array(sorted.prefix(5))
    }

    var body: some View {
        List(selection: $section) {
            Section {
                Label("Clientes", systemImage: "person.2")
                    .badge(active.count)
                    .tag(SidebarSection.clients)
                    .accessibilityIdentifier("sidebar.clients")
                Label("Paquerinhas", systemImage: "sparkles")
                    .badge(dueProspectCount > 0 ? Text("\(dueProspectCount)").foregroundStyle(Color.emphasis) : Text("\(prospectCount)"))
                    .help(dueProspectCount > 0 ? "\(dueProspectCount) na hora de falar" : "")
                    .tag(SidebarSection.prospects)
                    .accessibilityIdentifier("sidebar.prospects")
                Label("Aniversários", systemImage: "birthday.cake")
                    .tag(SidebarSection.birthdays)
                Label("Presentes", systemImage: "gift")
                    .tag(SidebarSection.gifts)
            }
            Section("Filtros") {
                stateGroup
                kindGroup
                attentionGroup
                if filters.isActive {
                    Button("Limpar filtros") {
                        filters.reset()
                        onFilter()
                    }
                    .buttonStyle(.link)
                    .foregroundStyle(Color.emphasis)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            Text("Onde Anotar")
                .font(.brand(15))
                .foregroundStyle(Color.brand)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .accessibilityHidden(true)
        }
    }

    private var stateGroup: some View {
        DisclosureGroup(isExpanded: $isStateExpanded) {
            if topStates.isEmpty {
                Text("Nenhum estado cadastrado").font(.callout).foregroundStyle(.secondary)
            } else {
                FlowLayout {
                    ForEach(topStates, id: \.code) { item in
                        FilterChip(title: item.code, count: item.count, isSelected: filters.stateCode == item.code) {
                            filters.stateCode = filters.stateCode == item.code ? nil : item.code
                            onFilter()
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        } label: {
            groupLabel("Estados com mais clientes", value: filters.stateCode)
        }
    }

    private var kindGroup: some View {
        DisclosureGroup(isExpanded: $isKindExpanded) {
            FlowLayout {
                ForEach(ClientKind.allCases) { kind in
                    FilterChip(title: kind.title, count: active.filter { $0.kind == kind }.count,
                               isSelected: filters.kind == kind) {
                        filters.kind = filters.kind == kind ? nil : kind
                        onFilter()
                    }
                }
            }
            .padding(.vertical, 4)
        } label: {
            groupLabel("Tipo", value: filters.kind?.title)
        }
    }

    private var attentionGroup: some View {
        DisclosureGroup(isExpanded: $isAttentionExpanded) {
            FlowLayout {
                ForEach(AttentionFilter.allCases) { attention in
                    let base = attention == .archived ? clients : active
                    FilterChip(title: attention.title, count: base.filter { attention.matches($0, settings: settings) }.count,
                               isSelected: filters.attention == attention) {
                        filters.attention = filters.attention == attention ? nil : attention
                        onFilter()
                    }
                }
            }
            .padding(.vertical, 4)
        } label: {
            groupLabel("Atenção", value: filters.attention == nil ? nil : "1 ativo")
        }
        .accessibilityIdentifier("filters.attention")
    }

    private func groupLabel(_ title: String, value: String?) -> some View {
        HStack {
            Text(title)
            Spacer()
            if let value {
                Text(value).fontWeight(.semibold).foregroundStyle(Color.emphasis)
            }
        }
    }
}
