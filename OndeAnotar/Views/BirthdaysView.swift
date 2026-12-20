import SwiftData
import SwiftUI

private struct BirthdayRowData: Identifiable {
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

/// Upcoming birthdays of clients and of each person in a couple.
struct BirthdaysView: View {
    let clients: [Client]
    let open: (Client) -> Void

    @State private var sheet: ClientSheet?

    private var rows: [BirthdayRowData] {
        clients
            .filter { !$0.isArchived }
            .flatMap { client in
                client.birthdays.map {
                    BirthdayRowData(id: $0.id, client: client, name: $0.name, date: $0.date, daysUntil: $0.daysUntil)
                }
            }
            .sorted { $0.daysUntil < $1.daysUntil }
    }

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
                    systemImage: "birthday.cake",
                    description: Text("Informe a data de aniversário no cadastro do cliente.")
                )
            } else {
                List {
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
            Text(Dates.inDays(row.daysUntil))
                .fontWeight(row.daysUntil <= 7 ? .semibold : .regular)
                .foregroundStyle(row.daysUntil <= 7 ? Color.emphasis : Color.secondary)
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
