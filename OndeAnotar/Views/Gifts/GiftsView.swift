import SwiftData
import SwiftUI

/// Every gift sent, newest first. A click opens the client's file.
struct GiftsView: View {
    let open: (Client) -> Void

    @Query(sort: \Gift.date, order: .reverse) private var gifts: [Gift]
    @State private var selection: Gift.ID?
    @State private var sheet: ClientSheet?

    private var total: Double { gifts.compactMap(\.value).reduce(0, +) }

    var body: some View {
        Group {
            if gifts.isEmpty {
                ContentUnavailableView(
                    "Nenhum presente enviado",
                    systemImage: "gift",
                    description: Text("Registre um presente no arquivo do cliente ou pela tela de aniversários.")
                )
            } else {
                table
            }
        }
        .background(Color.appBackground)
        .navigationTitle("Presentes")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { AppearanceToggleButton() }
        }
        .navigationSubtitle(total > 0
            ? "\(gifts.count) enviados · \(total.formatted(.currency(code: "BRL")))"
            : "\(gifts.count) enviados")
        .clientSheet($sheet)
    }

    private var table: some View {
        Table(gifts, selection: $selection) {
            TableColumn("Data") { Text(Dates.short($0.date)) }
                .width(min: 80, ideal: 90)
            TableColumn("Presente") { Text($0.title).fontWeight(.medium) }
            TableColumn("Ocasião") { Text($0.occasion) }
            TableColumn("Valor") { gift in
                Text(gift.value.map { $0.formatted(.currency(code: "BRL")) } ?? "—").monospacedDigit()
            }
            .width(min: 70, ideal: 90)
            TableColumn("Cliente") { gift in
                if let client = gift.client {
                    HStack(spacing: 6) {
                        Text(verbatim: client.numberMark).font(.brand(13)).foregroundStyle(Color.brand)
                        Text(client.name)
                    }
                }
            }
            TableColumn("") { _ in DisclosureIndicator() }
                .width(14)
        }
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: Gift.ID.self) { ids in
            if let gift = gift(for: ids), let client = gift.client {
                Button("Editar presente…") { sheet = .gift(client, gift) }
                Button("Abrir arquivo do cliente") { open(client) }
            }
        }
        .onChange(of: selection) { _, newValue in
            guard let id = newValue, let client = gifts.first(where: { $0.id == id })?.client else { return }
            selection = nil
            open(client)
        }
    }

    private func gift(for ids: Set<Gift.ID>) -> Gift? {
        guard let id = ids.first else { return nil }
        return gifts.first { $0.id == id }
    }
}
