import SwiftData
import SwiftUI

enum SecaoSidebar: Hashable {
    case clientes, aniversarios, presentes
}

struct ContentView: View {
    @Environment(EstadoApp.self) private var estado
    @Query(sort: \Cliente.numero, order: .reverse) private var clientes: [Cliente]
    @State private var secao: SecaoSidebar? = .clientes
    @State private var filtros = Filtros()
    @State private var caminho: [UUID] = []

    var body: some View {
        @Bindable var estado = estado
        NavigationSplitView {
            Sidebar(secao: $secao, filtros: filtros, clientes: clientes) {
                secao = .clientes
                caminho = []
            }
            .navigationSplitViewColumnWidth(min: 230, ideal: 260, max: 340)
        } detail: {
            NavigationStack(path: $caminho) {
                Group {
                    switch secao ?? .clientes {
                    case .clientes:
                        ListaClientesView(clientes: clientes, filtros: filtros, abrir: abrir)
                    case .aniversarios:
                        AniversariosView(clientes: clientes, abrir: abrir)
                    case .presentes:
                        PresentesView(abrir: abrir)
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    if let c = clientes.first(where: { $0.id == id }) {
                        ArquivoClienteView(cliente: c)
                    } else {
                        ContentUnavailableView("Cliente não encontrado", systemImage: "person.crop.circle.badge.questionmark")
                    }
                }
            }
        }
        .onChange(of: secao) { caminho = [] }
        #if DEBUG
        .onAppear {
            // Teste e capturas de tela: -abrir 30 abre o arquivo do cliente nº 30.
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "-abrir"), i + 1 < args.count, let n = Int(args[i + 1]),
               let c = clientes.first(where: { $0.numero == n }) {
                caminho = [c.id]
            }
        }
        #endif
        .sheet(isPresented: $estado.novoCliente) {
            ClienteFormView(cliente: nil) { novo in
                secao = .clientes
                caminho = [novo.id]
            }
        }
    }

    private func abrir(_ c: Cliente) {
        caminho.append(c.id)
    }
}

struct Sidebar: View {
    @Binding var secao: SecaoSidebar?
    var filtros: Filtros
    let clientes: [Cliente]
    var aoFiltrar: () -> Void

    // Os grupos de filtros começam fechados e lembram como a Marina os deixou.
    @AppStorage("filtros.uf.aberto") private var ufAberto = false
    @AppStorage("filtros.tipo.aberto") private var tipoAberto = false
    @AppStorage("filtros.atencao.aberto") private var atencaoAberto = false

    private var ativos: [Cliente] { clientes.filter { !$0.arquivado } }

    private var estadosTop: [(uf: String, total: Int)] {
        var contagem: [String: Int] = [:]
        for c in ativos where !c.uf.isEmpty {
            contagem[c.uf, default: 0] += 1
        }
        let lista: [(uf: String, total: Int)] = contagem.map { (uf: $0.key, total: $0.value) }
        let ordenada = lista.sorted { a, b in
            if a.total != b.total { return a.total > b.total }
            return a.uf < b.uf
        }
        return Array(ordenada.prefix(5))
    }

    var body: some View {
        List(selection: $secao) {
            Section {
                Label("Clientes", systemImage: "person.2")
                    .badge(ativos.count)
                    .tag(SecaoSidebar.clientes)
                Label("Aniversários", systemImage: "birthday.cake")
                    .tag(SecaoSidebar.aniversarios)
                Label("Presentes", systemImage: "gift")
                    .tag(SecaoSidebar.presentes)
            }
            Section("Filtros") {
                grupoEstados
                grupoTipo
                grupoAtencao
                if filtros.ativo {
                    Button("Limpar filtros") {
                        filtros.limpar()
                        aoFiltrar()
                    }
                    .buttonStyle(.link)
                    .foregroundStyle(Color.destaque)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            Text("Onde Anotar")
                .font(.marca(15))
                .foregroundStyle(Color.marca)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
    }

    private var grupoEstados: some View {
        DisclosureGroup(isExpanded: $ufAberto) {
            if estadosTop.isEmpty {
                Text("Nenhum estado cadastrado").font(.callout).foregroundStyle(.secondary)
            } else {
                FlowLayout {
                    ForEach(estadosTop, id: \.uf) { item in
                        chipEstado(item.uf, total: item.total)
                    }
                }
                .padding(.vertical, 4)
            }
        } label: {
            rotulo("Estados com mais clientes", valor: filtros.uf)
        }
    }

    private func chipEstado(_ uf: String, total: Int) -> some View {
        Chip(titulo: uf, contagem: total, ativo: filtros.uf == uf) {
            filtros.uf = filtros.uf == uf ? nil : uf
            aoFiltrar()
        }
    }

    private var grupoTipo: some View {
        DisclosureGroup(isExpanded: $tipoAberto) {
            FlowLayout {
                ForEach(TipoCliente.allCases) { t in
                    chipTipo(t)
                }
            }
            .padding(.vertical, 4)
        } label: {
            rotulo("Tipo", valor: filtros.tipo?.titulo)
        }
    }

    private func chipTipo(_ t: TipoCliente) -> some View {
        let total = ativos.filter { $0.tipo == t }.count
        return Chip(titulo: t.titulo, contagem: total, ativo: filtros.tipo == t) {
            filtros.tipo = filtros.tipo == t ? nil : t
            aoFiltrar()
        }
    }

    private var grupoAtencao: some View {
        DisclosureGroup(isExpanded: $atencaoAberto) {
            FlowLayout {
                ForEach(Atencao.allCases) { a in
                    chipAtencao(a)
                }
            }
            .padding(.vertical, 4)
        } label: {
            rotulo("Atenção", valor: filtros.atencao == nil ? nil : "1 ativo")
        }
    }

    private func chipAtencao(_ a: Atencao) -> some View {
        let base: [Cliente] = a == .arquivados ? clientes : ativos
        let total = base.filter { a.aplica($0) }.count
        return Chip(titulo: a.titulo, contagem: total, ativo: filtros.atencao == a) {
            filtros.atencao = filtros.atencao == a ? nil : a
            aoFiltrar()
        }
    }

    private func rotulo(_ titulo: String, valor: String?) -> some View {
        HStack {
            Text(titulo)
            Spacer()
            if let valor {
                Text(valor).fontWeight(.semibold).foregroundStyle(Color.destaque)
            }
        }
    }
}
