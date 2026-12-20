import SwiftData
import SwiftUI

private struct LinhaAniversario: Identifiable {
    let id: UUID
    let cliente: Cliente
    let nome: String
    let data: Date
    let dias: Int
}

private struct GrupoAniversario: Identifiable {
    let id: String
    var itens: [LinhaAniversario]
}

private struct PresenteParaCliente: Identifiable {
    let id = UUID()
    let cliente: Cliente
}

/// Próximos aniversários de clientes e de cada pessoa dos casais.
struct AniversariosView: View {
    let clientes: [Cliente]
    let abrir: (Cliente) -> Void

    @State private var presente: PresenteParaCliente?

    private var linhas: [LinhaAniversario] {
        clientes
            .filter { !$0.arquivado }
            .flatMap { c in
                c.aniversarios.map { LinhaAniversario(id: $0.id, cliente: c, nome: $0.nome, data: $0.data, dias: $0.dias) }
            }
            .sorted { $0.dias < $1.dias }
    }

    /// "Próximos 30 dias" e depois um grupo por mês, na ordem em que chegam.
    private var grupos: [GrupoAniversario] {
        var g: [GrupoAniversario] = []
        for l in linhas {
            let titulo = l.dias <= 30 ? "Próximos 30 dias" : Datas.mes(l.data)
            if g.last?.id == titulo {
                g[g.count - 1].itens.append(l)
            } else {
                g.append(GrupoAniversario(id: titulo, itens: [l]))
            }
        }
        return g
    }

    var body: some View {
        Group {
            if linhas.isEmpty {
                ContentUnavailableView(
                    "Nenhum aniversário cadastrado",
                    systemImage: "birthday.cake",
                    description: Text("Informe a data de aniversário no cadastro do cliente.")
                )
            } else {
                List {
                    ForEach(grupos) { grupo in
                        Section(grupo.id) {
                            ForEach(grupo.itens) { linha($0) }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.fundo)
        .navigationTitle("Aniversários")
        .sheet(item: $presente) { p in
            PresenteFormView(cliente: p.cliente, presente: nil, ocasiaoInicial: "Aniversário")
        }
    }

    private func linha(_ l: LinhaAniversario) -> some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(l.data.formatted(.dateTime.day().locale(Datas.locale)))
                    .font(.marca(20))
                    .foregroundStyle(Color.marca)
                Text(l.data.formatted(.dateTime.month(.abbreviated).locale(Datas.locale)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(l.nome).fontWeight(.semibold)
                Text(l.nome == l.cliente.nome ? "Cliente nº \(l.cliente.numero)" : "Nº \(l.cliente.numero) · \(l.cliente.nome)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Datas.emQuantos(dias: l.dias))
                .fontWeight(l.dias <= 7 ? .semibold : .regular)
                .foregroundStyle(l.dias <= 7 ? Color.destaque : Color.secondary)
            Button("Registrar presente") { presente = PresenteParaCliente(cliente: l.cliente) }
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { abrir(l.cliente) }
    }
}
