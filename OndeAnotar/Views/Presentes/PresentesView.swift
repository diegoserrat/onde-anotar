import SwiftData
import SwiftUI

/// Todos os presentes enviados, do mais recente para o mais antigo.
struct PresentesView: View {
    let abrir: (Cliente) -> Void

    @Query(sort: \Presente.data, order: .reverse) private var presentes: [Presente]
    @State private var selecao: Presente.ID?

    private var total: Double { presentes.compactMap(\.valor).reduce(0, +) }

    var body: some View {
        Group {
            if presentes.isEmpty {
                ContentUnavailableView(
                    "Nenhum presente enviado",
                    systemImage: "gift",
                    description: Text("Registre um presente no arquivo do cliente ou pela tela de aniversários.")
                )
            } else {
                Table(presentes, selection: $selecao) {
                    TableColumn("Data") { p in Text(Datas.curta(p.data)) }
                        .width(min: 80, ideal: 90)
                    TableColumn("Presente") { p in Text(p.descricao).fontWeight(.medium) }
                    TableColumn("Ocasião") { p in Text(p.ocasiao) }
                    TableColumn("Valor") { p in
                        Text(p.valor.map { $0.formatted(.currency(code: "BRL")) } ?? "—").monospacedDigit()
                    }
                    .width(min: 70, ideal: 90)
                    TableColumn("Cliente") { p in
                        if let c = p.cliente {
                            HStack(spacing: 6) {
                                Text(verbatim: "\(c.numero)").font(.marca(13)).foregroundStyle(Color.marca)
                                Text(c.nome)
                            }
                        }
                    }
                }
                .alternatingRowBackgrounds(.disabled)
                .scrollContentBackground(.hidden)
                .onChange(of: selecao) { _, novo in
                    guard let novo, let c = presentes.first(where: { $0.id == novo })?.cliente else { return }
                    selecao = nil
                    abrir(c)
                }
            }
        }
        .background(Color.fundo)
        .navigationTitle("Presentes")
        .navigationSubtitle(total > 0 ? "\(presentes.count) enviados · \(total.formatted(.currency(code: "BRL")))" : "\(presentes.count) enviados")
    }
}
