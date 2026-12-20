import SwiftData
import SwiftUI

/// Painel inicial: a lista de clientes. Um clique abre o arquivo do cliente.
struct ListaClientesView: View {
    let clientes: [Cliente]
    var filtros: Filtros
    let abrir: (Cliente) -> Void

    @Environment(EstadoApp.self) private var estado
    @State private var busca = ""
    @State private var ordem = [KeyPathComparator(\Cliente.numero, order: .reverse)]
    @State private var selecao: Cliente.ID?

    private var linhas: [Cliente] {
        clientes
            .filter { filtros.aplica($0) && $0.corresponde(busca: busca) }
            .sorted(using: ordem)
    }

    private var subtitulo: String {
        var partes = ["\(linhas.count) cliente(s)"]
        if let uf = filtros.uf { partes.append(uf) }
        if let t = filtros.tipo { partes.append(t.titulo) }
        if let a = filtros.atencao { partes.append(a.titulo) }
        return partes.joined(separator: " · ")
    }

    var body: some View {
        Group {
            if clientes.isEmpty {
                ContentUnavailableView {
                    Label("Nenhum cliente ainda", systemImage: "person.crop.rectangle.stack")
                } description: {
                    Text("Cadastre o primeiro cliente ou importe a lista atual de uma planilha CSV em Ajustes (⌘,).")
                } actions: {
                    Button("Novo cliente") { estado.novoCliente = true }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                tabela
            }
        }
        .background(Color.fundo)
        .navigationTitle("Clientes")
        .navigationSubtitle(subtitulo)
        .searchable(text: $busca, placement: .toolbar, prompt: "Nome, telefone ou nº")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    estado.novoCliente = true
                } label: {
                    Label("Novo cliente", systemImage: "plus")
                }
                .help("Novo cliente (⌘N)")
            }
        }
    }

    private var tabela: some View {
        Table(linhas, selection: $selecao, sortOrder: $ordem) {
            TableColumn("Nome", value: \.nome) { c in CelulaNome(cliente: c) }
                .width(min: 200, ideal: 260)
            TableColumn("Último contato", value: \.ultimoContatoData) { c in CelulaUltimoContato(cliente: c) }
                .width(min: 130, ideal: 160)
            TableColumn("Aniversário", value: \.diasAteAniversario) { c in
                Text(c.aniversarioTexto.isEmpty ? "—" : c.aniversarioTexto)
                    .foregroundStyle(c.diasAteAniversario <= 7 ? Color.destaque : Color.primary)
            }
            .width(min: 80, ideal: 100)
            TableColumn("UF", value: \.uf)
                .width(min: 32, ideal: 40, max: 60)
            TableColumn("Tipo", value: \.tipoTitulo) { c in Etiqueta(texto: c.tipo.titulo) }
                .width(min: 80, ideal: 90)
            TableColumn("Contato", value: \.telefone) { c in CelulaContato(cliente: c) }
                .width(min: 150, ideal: 200)
            TableColumn("Encontros", value: \.totalEncontros) { c in
                Text("\(c.totalEncontros)").monospacedDigit().fontWeight(.semibold)
            }
            .width(min: 60, ideal: 70)
        }
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .overlay {
            if linhas.isEmpty {
                if busca.isEmpty {
                    ContentUnavailableView("Nenhum cliente com esses filtros", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: busca)
                }
            }
        }
        .onChange(of: selecao) { _, novo in
            guard let novo, let c = clientes.first(where: { $0.id == novo }) else { return }
            selecao = nil
            abrir(c)
        }
    }
}

private struct CelulaNome: View {
    let cliente: Cliente

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "\(cliente.numero)")
                .font(.marca(14))
                .foregroundStyle(Color.marca)
                .frame(minWidth: 26, alignment: .trailing)
            Text(cliente.nome).fontWeight(.semibold)
            if cliente.arquivado { Etiqueta(texto: "Arquivado", cor: .secondary) }
        }
    }
}

private struct CelulaUltimoContato: View {
    let cliente: Cliente

    var body: some View {
        if let u = cliente.ultimoContato {
            VStack(alignment: .leading, spacing: 1) {
                Text(Datas.curta(u.data)).fontWeight(.semibold).foregroundStyle(Color.destaque)
                Text("\(u.meio.titulo) · \(Datas.haQuanto(u.data))").font(.caption).foregroundStyle(.secondary)
            }
        } else {
            Text("Nenhum").foregroundStyle(.secondary)
        }
    }
}

private struct CelulaContato: View {
    let cliente: Cliente

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(cliente.telefone.isEmpty ? "—" : cliente.telefone)
            if !cliente.email.isEmpty {
                Text(cliente.email).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
