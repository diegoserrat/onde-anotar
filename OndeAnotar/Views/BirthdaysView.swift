import SwiftData
import SwiftUI

/// One birthday: of a client, or of one person in a couple.
struct BirthdayRowData: Identifiable {
    let id: UUID
    let client: Client
    let name: String
    let date: Date
    let daysUntil: Int
}

private struct BirthdayGroup: Identifiable {
    let id: String
    var rows: [BirthdayRowData]
}

/// Birthdays of clients and prospects (and of each person in a couple).
enum BirthdayAlerts {
    static func all(in clients: [Client]) -> [BirthdayRowData] {
        clients
            .filter { !$0.isArchived }
            .flatMap { client in
                client.birthdays.map {
                    BirthdayRowData(id: $0.id, client: client, name: $0.name, date: $0.date, daysUntil: $0.daysUntil)
                }
            }
            .sorted { $0.daysUntil < $1.daysUntil }
    }

    /// Birthdays inside the alert window set in Settings ("1 semana antes" by default).
    static func upcoming(in clients: [Client], settings: ReminderSettings) -> [BirthdayRowData] {
        all(in: clients).filter { settings.announcesBirthday(inDays: $0.daysUntil) }
    }
}

/// Upcoming birthdays of clients and of each person in a couple, with an alert at the
/// top for those inside the window chosen in Settings.
struct BirthdaysView: View {
    let clients: [Client]
    let settings: ReminderSettings
    let open: (Client) -> Void

    @State private var sheet: ClientSheet?

    private var rows: [BirthdayRowData] { BirthdayAlerts.all(in: clients) }
    private var upcoming: [BirthdayRowData] { BirthdayAlerts.upcoming(in: clients, settings: settings) }

    /// "Próximos 30 dias", then one group per month in order.
    private var groups: [BirthdayGroup] {
        var result: [BirthdayGroup] = []
        for row in rows {
            let title = row.daysUntil <= 30 ? "Próximos 30 dias" : Dates.monthName(row.date)
            if result.last?.id == title {
                result[result.count - 1].rows.append(row)
            } else {
                result.append(BirthdayGroup(id: title, rows: [row]))
            }
        }
        return result
    }

    var body: some View {
        Group {
            if rows.isEmpty {
                ContentUnavailableView(
                    "Nenhum aniversário cadastrado",
                    section: .birthdays,
                    description: Text("Informe a data de aniversário no cadastro do cliente.")
                )
            } else {
                List {
                    if settings.birthdayAlertsEnabled {
                        BirthdayAlert(upcoming: upcoming, settings: settings, open: open) { sheet = $0 }
                            .listRowSeparator(.hidden)
                            .padding(.bottom, 6)
                    }
                    ForEach(groups) { group in
                        Section(group.id) {
                            ForEach(group.rows) { row($0) }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.appBackground)
        .navigationTitle("Aniversários")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { AppearanceToggleButton() }
        }
        .clientSheet($sheet)
    }

    private func row(_ row: BirthdayRowData) -> some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(row.date.formatted(.dateTime.day().locale(Dates.locale)))
                    .font(.brand(20))
                    .foregroundStyle(Color.brand)
                Text(row.date.formatted(.dateTime.month(.abbreviated).locale(Dates.locale)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.name).fontWeight(.semibold)
                Text(row.name == row.client.name ? row.client.stageDescription : row.client.reference)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            let isSoon = settings.announcesBirthday(inDays: row.daysUntil)
            Text(Dates.inDays(row.daysUntil))
                .fontWeight(isSoon ? .semibold : .regular)
                .foregroundStyle(isSoon ? Color.emphasis : Color.secondary)
            Button("Registrar presente") { sheet = .gift(row.client, occasion: "Aniversário") }
                .buttonStyle(.borderless)
            DisclosureIndicator()
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { open(row.client) }
        .contextMenu {
            ClientActions(client: row.client, open: open) { sheet = $0 }
        }
        .accessibilityAction(named: "Abrir arquivo do cliente") { open(row.client) }
    }
}

/// Top of the Aniversários screen: who has a birthday inside the alert window, with a
/// shortcut to log the gift. Shows the window ("1 semana antes") so Marina knows why.
private struct BirthdayAlert: View {
    let upcoming: [BirthdayRowData]
    let settings: ReminderSettings
    let open: (Client) -> Void
    let present: (ClientSheet) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if upcoming.isEmpty {
                Image(systemName: "checkmark.circle")
                    .font(.title2)
                    .foregroundStyle(Color.secondary)
            } else {
                AnimatedSectionIcon(kind: .birthdays, size: 26)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(upcoming.isEmpty ? "Nenhum aniversário chegando" : "Aniversários chegando")
                    .font(.headline)
                Text("Aviso: \(BirthdayLead.title(settings.birthdayLeadDays).lowercased()). Dá para mudar em Ajustes.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                ForEach(upcoming) { row in
                    HStack {
                        Button(row.name) { open(row.client) }
                            .buttonStyle(.link)
                        Text(Dates.inDays(row.daysUntil)).foregroundStyle(.secondary)
                        Spacer()
                        Button("Registrar presente") { present(.gift(row.client, occasion: "Aniversário")) }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.emphasis.opacity(upcoming.isEmpty ? 0.03 : 0.08), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.emphasis.opacity(upcoming.isEmpty ? 0.12 : 0.35)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("birthdayAlert")
    }
}
