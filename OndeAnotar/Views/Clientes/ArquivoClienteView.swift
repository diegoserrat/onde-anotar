import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum TiposPlanilha {
    static var todos: [UTType] {
        [.spreadsheet, .commaSeparatedText] + ["xlsx", "xls", "numbers", "ods"].compactMap { UTType(filenameExtension: $0) }
    }
}

/// Arquivo do cliente: dados recolhidos, planilha, encontros, contatos e presentes.
struct ArquivoClienteView: View {
    @Bindable var cliente: Cliente
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var dadosAbertos = false
    @State private var editandoCliente = false
    @State private var encontroSheet: Edicao<Encontro>?
    @State private var contatoSheet: Edicao<Contato>?
    @State private var presenteSheet: Edicao<Presente>?
    @State private var confirmarExclusao = false
    @State private var anexandoPlanilha = false
    @State private var trocandoLink = false
    @State private var linkPlanilha = ""
    @State private var erro: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                cabecalho
                dados
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 18) {
                        VStack(spacing: 18) { planilha; encontros }
                            .frame(minWidth: 440)
                        VStack(spacing: 18) { contatos; presentes }
                            .frame(width: 340)
                    }
                    VStack(spacing: 18) { planilha; encontros; contatos; presentes }
                }
            }
            .padding(24)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.fundo)
        .navigationTitle(cliente.nome)
        .navigationSubtitle("Cliente nº \(cliente.numero)")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    editandoCliente = true
                } label: {
                    Label("Editar cliente", systemImage: "pencil")
                }
                Menu {
                    Button(cliente.arquivado ? "Desarquivar" : "Arquivar") {
                        cliente.arquivado.toggle()
                        try? ctx.save()
                    }
                    Divider()
                    Button("Excluir cliente…", role: .destructive) { confirmarExclusao = true }
                } label: {
                    Label("Mais", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $editandoCliente) { ClienteFormView(cliente: cliente) }
        .sheet(item: $encontroSheet) { EncontroFormView(cliente: cliente, encontro: $0.item) }
        .sheet(item: $contatoSheet) { ContatoFormView(cliente: cliente, contato: $0.item) }
        .sheet(item: $presenteSheet) { PresenteFormView(cliente: cliente, presente: $0.item) }
        .confirmationDialog("Excluir \(cliente.nome)?", isPresented: $confirmarExclusao, titleVisibility: .visible) {
            Button("Excluir", role: .destructive, action: excluir)
        } message: {
            Text("Apaga o cliente com todos os encontros, contatos e presentes. O nº \(cliente.numero) não será usado de novo. Para só tirar da lista, use Arquivar.")
        }
        .fileImporter(isPresented: $anexandoPlanilha, allowedContentTypes: TiposPlanilha.todos, onCompletion: anexar)
        .alert("Link da planilha", isPresented: $trocandoLink) {
            TextField("https://docs.google.com/spreadsheets/…", text: $linkPlanilha)
            Button("Salvar", action: vincular)
            Button("Cancelar", role: .cancel) { linkPlanilha = "" }
        }
        .alert("Não deu certo", isPresented: Binding(get: { erro != nil }, set: { if !$0 { erro = nil } })) {
            Button("OK") {}
        } message: {
            Text(erro ?? "")
        }
    }

    // MARK: Cabeçalho e dados

    private var cabecalho: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(verbatim: "Nº \(cliente.numero)")
                .font(.marca(30))
                .foregroundStyle(Color.marca)
            Text(cliente.nome)
                .font(.title.bold())
            Etiqueta(texto: cliente.tipo.titulo)
            if cliente.arquivado { Etiqueta(texto: "Arquivado", cor: .destaque) }
        }
    }

    private var dados: some View {
        DisclosureGroup(isExpanded: $dadosAbertos) {
            VStack(alignment: .leading, spacing: 14) {
                Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 12) {
                    GridRow {
                        campo("Telefone", cliente.telefone)
                        campo("E-mail", cliente.email)
                        campo("UF", cliente.uf)
                    }
                    GridRow {
                        campo("Endereço", cliente.endereco)
                        campo("Cidade", cliente.cidade)
                        campo("Gênero", cliente.generoDescricao)
                    }
                    GridRow {
                        campo("Aniversário", cliente.aniversarioTexto)
                        campo("Encontros feitos", "\(cliente.totalEncontros)")
                        campo("Cliente desde", Datas.curta(cliente.criadoEm))
                    }
                }
                if cliente.tipo == .casal {
                    ForEach(cliente.pessoasOrdenadas) { p in
                        Divider()
                        Text(p.nome.isEmpty ? "Pessoa \(p.ordem + 1)" : p.nome).font(.subheadline.bold())
                        Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 12) {
                            GridRow {
                                campo("Gênero", p.genero.titulo)
                                campo("Aniversário", p.aniversario.map(Datas.diaMes) ?? "")
                                campo("Telefone", p.telefone)
                                campo("E-mail", p.email)
                            }
                        }
                    }
                }
                if !cliente.observacoes.aparado.isEmpty {
                    Divider()
                    campo("Observações", cliente.observacoes)
                }
                Text("ID \(cliente.id.uuidString)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
            }
            .padding(.top, 10)
        } label: {
            Button {
                withAnimation { dadosAbertos.toggle() }
            } label: {
                Text("Dados do cliente")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Color.cartao, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.linha))
    }

    private func campo(_ titulo: String, _ valor: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo).font(.caption).foregroundStyle(.secondary)
            Text(valor.aparado.isEmpty ? "—" : valor).textSelection(.enabled)
        }
    }

    // MARK: Planilha

    private var planilha: some View {
        Cartao(titulo: "Planilha") {
            if cliente.temPlanilha {
                Button("Abrir planilha", action: abrirPlanilha)
                    .buttonStyle(.borderedProminent)
            }
        } conteudo: {
            if cliente.temPlanilha {
                HStack(spacing: 12) {
                    Image(systemName: "tablecells.fill")
                        .font(.title)
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cliente.nomePlanilha).fontWeight(.semibold)
                        Text(cliente.planilhaURL.isEmpty ? "Arquivo anexado" : cliente.planilhaURL)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Menu {
                        Button("Trocar link…") {
                            linkPlanilha = cliente.planilhaURL
                            trocandoLink = true
                        }
                        Button("Anexar arquivo…") { anexandoPlanilha = true }
                        Divider()
                        Button("Desvincular planilha", role: .destructive) {
                            cliente.planilhaURL = ""
                            cliente.planilhaArquivo = nil
                            cliente.planilhaArquivoNome = ""
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            } else {
                Label("Obrigatória: vincule a planilha deste cliente para registrar encontros.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.destaque)
                HStack {
                    TextField("Cole o link do Google Sheets", text: $linkPlanilha)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(vincular)
                    Button("Vincular", action: vincular)
                        .disabled(linkPlanilha.aparado.isEmpty)
                }
                Button("Ou anexar um arquivo (.xlsx, .numbers, .csv)…") { anexandoPlanilha = true }
                    .buttonStyle(.link)
            }
        }
    }

    private func vincular() {
        guard !linkPlanilha.aparado.isEmpty else { return }
        guard Links.url(linkPlanilha) != nil else {
            erro = "Esse link não parece válido. Copie o endereço da planilha na barra do navegador."
            return
        }
        cliente.planilhaURL = Links.normalizar(linkPlanilha)
        linkPlanilha = ""
        try? ctx.save()
    }

    private func abrirPlanilha() {
        if !cliente.planilhaURL.aparado.isEmpty {
            if let url = Links.url(cliente.planilhaURL) {
                openURL(url)
            } else {
                erro = "O link salvo não é válido. Use Trocar link."
            }
            return
        }
        guard let dados = cliente.planilhaArquivo else { return }
        let nome = cliente.planilhaArquivoNome.isEmpty ? "planilha-\(cliente.numero).xlsx" : cliente.planilhaArquivoNome
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(nome)
        do {
            try dados.write(to: url, options: .atomic)
            NSWorkspace.shared.open(url)
        } catch {
            erro = "Não consegui abrir o arquivo: \(error.localizedDescription)"
        }
    }

    private func anexar(_ resultado: Result<URL, Error>) {
        switch resultado {
        case .success(let url):
            let acesso = url.startAccessingSecurityScopedResource()
            defer { if acesso { url.stopAccessingSecurityScopedResource() } }
            do {
                cliente.planilhaArquivo = try Data(contentsOf: url)
                cliente.planilhaArquivoNome = url.lastPathComponent
                try? ctx.save()
            } catch {
                erro = "Não consegui ler o arquivo: \(error.localizedDescription)"
            }
        case .failure(let e):
            erro = e.localizedDescription
        }
    }

    // MARK: Encontros

    private var encontros: some View {
        Cartao(titulo: "Encontros · \(cliente.totalEncontros)") {
            Button {
                encontroSheet = Edicao(item: nil)
            } label: {
                Label("Novo encontro", systemImage: "plus")
            }
        } conteudo: {
            let lista = cliente.encontrosOrdenados
            if lista.isEmpty {
                Text("Nenhum encontro registrado ainda.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lista) { e in
                        if e.id != lista.first?.id { Divider() }
                        LinhaEncontro(encontro: e)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                            .onTapGesture { encontroSheet = Edicao(item: e) }
                            .contextMenu {
                                Button("Editar…") { encontroSheet = Edicao(item: e) }
                                Button("Excluir", role: .destructive) {
                                    ctx.delete(e)
                                    try? ctx.save()
                                }
                            }
                    }
                }
            }
        }
    }

    // MARK: Contatos

    private var contatos: some View {
        Cartao(titulo: "Contatos") {
            Button {
                contatoSheet = Edicao(item: nil)
            } label: {
                Label("Contato", systemImage: "plus")
            }
        } conteudo: {
            let historico = cliente.historico
            if historico.isEmpty {
                Text("Nenhum contato registrado.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(historico.enumerated()), id: \.element.id) { i, item in
                        LinhaHistorico(item: item, ultimo: i == 0)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if let c = item.contato { contatoSheet = Edicao(item: c) }
                            }
                            .contextMenu {
                                if let c = item.contato {
                                    Button("Editar…") { contatoSheet = Edicao(item: c) }
                                    Button("Excluir", role: .destructive) {
                                        ctx.delete(c)
                                        try? ctx.save()
                                    }
                                } else {
                                    Text("Encontros são editados no cartão Encontros")
                                }
                            }
                    }
                }
            }
        }
    }

    // MARK: Presentes

    private var presentes: some View {
        Cartao(titulo: "Presentes") {
            Button {
                presenteSheet = Edicao(item: nil)
            } label: {
                Label("Presente", systemImage: "plus")
            }
        } conteudo: {
            let lista = cliente.presentesOrdenados
            if lista.isEmpty {
                Text("Nenhum presente enviado.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(lista) { p in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "gift.fill").foregroundStyle(Color.destaque)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.descricao).fontWeight(.medium)
                                Text([Datas.curta(p.data), p.ocasiao, p.valor.map { $0.formatted(.currency(code: "BRL")) } ?? ""]
                                    .filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { presenteSheet = Edicao(item: p) }
                        .contextMenu {
                            Button("Editar…") { presenteSheet = Edicao(item: p) }
                            Button("Excluir", role: .destructive) {
                                ctx.delete(p)
                                try? ctx.save()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Ações

    private func excluir() {
        let alvo = cliente
        Numeracao.registrar(alvo.numero)
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            ctx.delete(alvo)
            try? ctx.save()
        }
    }
}

private struct LinhaEncontro: View {
    let encontro: Encontro

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Encontro \(encontro.numero)").fontWeight(.semibold)
                if encontro.rascunho { Etiqueta(texto: "Rascunho", cor: .destaque) }
                Spacer()
                Text(Datas.curta(encontro.data)).foregroundStyle(.secondary)
            }
            Text(encontro.anotacoes.aparado.isEmpty ? "Sem anotações" : encontro.anotacoes)
                .lineLimit(4)
                .foregroundStyle(encontro.anotacoes.aparado.isEmpty ? Color.secondary : Color.primary)
            HStack(spacing: 12) {
                Requisito(ok: !encontro.anotacoes.aparado.isEmpty, texto: "Anotações")
                Requisito(ok: !encontro.planilhaURL.aparado.isEmpty, texto: "Planilha")
            }
        }
    }
}

private struct LinhaHistorico: View {
    let item: ItemHistorico
    let ultimo: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(ultimo ? Color.destaque : Color.linha)
                .frame(width: 10, height: 10)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Image(systemName: item.meio.simbolo).foregroundStyle(.secondary)
                    Text(item.meio.titulo)
                    Spacer()
                    Text(Datas.curta(item.data)).foregroundStyle(.secondary)
                }
                .fontWeight(ultimo ? .semibold : .regular)
                if !item.resumo.isEmpty {
                    Text(item.resumo).font(.callout).foregroundStyle(.secondary)
                }
                if ultimo {
                    Text("Último contato, \(Datas.haQuanto(item.data))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.destaque)
                }
            }
        }
    }
}
