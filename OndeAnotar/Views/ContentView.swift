import SwiftData
import SwiftUI

enum SidebarSection: Hashable {
    case clients, prospects, birthdays, gifts
    /// Ajustes: a page of the window, opened from the bottom of the sidebar or with ⌘,.
    case settings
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
    @AppStorage(ReminderSettings.Keys.birthdayAlertsEnabled) private var birthdayAlertsEnabled = true
    @AppStorage(ReminderSettings.Keys.birthdayLeadDays)
    private var birthdayLeadDays = ReminderSettings.defaultBirthdayLeadDays
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    private var settings: ReminderSettings {
        ReminderSettings(clientIntervalDays: clientIntervalDays, prospectIntervalDays: prospectIntervalDays,
                         birthdayAlertsEnabled: birthdayAlertsEnabled, birthdayLeadDays: birthdayLeadDays)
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
                    soonBirthdayCount: BirthdayAlerts.upcoming(in: clients, settings: settings).count,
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
                        BirthdaysView(clients: clients, settings: settings, open: open)
                    case .gifts:
                        GiftsView(open: open)
                    case .settings:
                        SettingsView()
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
        .onChange(of: appState.settingsRequests) {
            section = .settings
            path = []
        }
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
    /// Birthdays inside the alert window set in Settings.
    let soonBirthdayCount: Int
    let settings: ReminderSettings
    var onFilter: () -> Void

    // Filter groups start collapsed and remember how Marina left them.
    @AppStorage("filters.state.expanded") private var isStateExpanded = false
    @AppStorage("filters.kind.expanded") private var isKindExpanded = false
    @AppStorage("filters.attention.expanded") private var isAttentionExpanded = false
    /// Each change plays the icon's animation: opening the section or passing the mouse over it.
    @State private var iconTriggers: [SidebarSection: Int] = [:]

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
                sectionLabel("Clientes", icon: .clients, section: .clients)
                    .badge(active.count)
                    .tag(SidebarSection.clients)
                    .accessibilityIdentifier("sidebar.clients")
                sectionLabel("Paquerinhas", icon: .prospects, section: .prospects)
                    .badge(dueProspectCount > 0 ? Text("\(dueProspectCount)").foregroundStyle(Color.emphasis) : Text("\(prospectCount)"))
                    .help(dueProspectCount > 0 ? "\(dueProspectCount) na hora de falar" : "")
                    .tag(SidebarSection.prospects)
                    .accessibilityIdentifier("sidebar.prospects")
                sectionLabel("Aniversários", icon: .birthdays, section: .birthdays)
                    .badge(soonBirthdayCount > 0 ? Text("\(soonBirthdayCount)").foregroundStyle(Color.emphasis) : nil)
                    .help(soonBirthdayCount > 0 ? "\(soonBirthdayCount) aniversário(s) chegando" : "")
                    .tag(SidebarSection.birthdays)
                    .accessibilityIdentifier("sidebar.birthdays")
                sectionLabel("Presentes", icon: .gifts, section: .gifts)
                    .tag(SidebarSection.gifts)
                    .accessibilityIdentifier("sidebar.gifts")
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
            VStack(alignment: .leading, spacing: 8) {
                Divider()
                settingsButton
                    .padding(.horizontal, 10)
                Text("Onde Anotar")
                    .font(.brand(15))
                    .foregroundStyle(Color.brand)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: section) {
            if let section { iconTriggers[section, default: 0] += 1 }
        }
        .onAppear {
            // Something waiting: the icon moves once when the window opens.
            if dueProspectCount > 0 { iconTriggers[.prospects, default: 0] += 1 }
            if soonBirthdayCount > 0 { iconTriggers[.birthdays, default: 0] += 1 }
        }
    }

    private func sectionLabel(_ title: String, icon: SectionIconKind, section: SidebarSection) -> some View {
        Label {
            Text(title)
        } icon: {
            SectionIcon(kind: icon, size: 18, trigger: iconTriggers[section, default: 0])
        }
        .onHover { inside in
            if inside { iconTriggers[section, default: 0] += 1 }
        }
    }

    /// "Ajustes" at the bottom of the sidebar, just above the app's name. It looks like a sidebar
    /// row and is highlighted while the page is open.
    private var settingsButton: some View {
        let isOpen = section == .settings
        return Button {
            section = .settings
        } label: {
            HStack(spacing: 8) {
                SettingsGear(trigger: iconTriggers[.settings, default: 0])
                    .foregroundStyle(isOpen ? Color.white : Color.brand)
                    .frame(width: 18)
                Text("Ajustes")
                    .fontWeight(isOpen ? .medium : .regular)
                Spacer()
                Text("⌘,")
                    .font(.caption)
                    .foregroundStyle(isOpen ? Color.white.opacity(0.75) : Color.secondary)
            }
            .foregroundStyle(isOpen ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(isOpen ? Color(nsColor: .selectedContentBackgroundColor) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6))
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { iconTriggers[.settings, default: 0] += 1 }
        }
        .accessibilityLabel("Ajustes")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityIdentifier("sidebar.settings")
        .help("Alertas, aparência e dados (⌘,)")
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
