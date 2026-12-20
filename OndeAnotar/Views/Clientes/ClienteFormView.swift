import SwiftData
import SwiftUI

private struct PessoaRascunho: Identifiable {
    var id = UUID()
    var existente: Pessoa?
    var nome = ""
    var genero: Genero = .naoInformado
    var temAniversario = false
    var aniversario = Date.now
    var telefone = ""
    var email = ""
}

/// Cadastro e edição do cliente.
struct ClienteFormView: View {
    let cliente: Cliente?
    var aoCriar: ((Cliente) -> Void)? = nil

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Numeracao.chave) private var maiorEmitido = 0

    @State private var numero = 0
    @State private var nome = ""
    @State private var tipo: TipoCliente = .individual
    @State private var genero: Genero = .naoInformado
    @State private var temAniversario = false
    @State private var aniversario = Date.now
    @State private var telefone = ""
    @State private var email = ""
    @State private var endereco = ""
    @State private var cidade = ""
    @State private var uf = ""
    @State private var observacoes = ""
    @State private var planilhaURL = ""
    @State private var planilhaNome = ""
    @State private var pessoas: [PessoaRascunho] = [PessoaRascunho(), PessoaRascunho()]
    @State private var carregado = false

    private var sugestao: Int { Numeracao.proximo(em: ctx, maiorEmitido: maiorEmitido) }
    private var numeroEmUso: Bool { Numeracao.emUso(numero, exceto: cliente?.id, em: ctx) }
    private var linkInvalido: Bool { !planilhaURL.aparado.isEmpty && Links.url(planilhaURL) == nil }
    private var valido: Bool { !nome.aparado.isEmpty && numero > 0 && !numeroEmUso && !linkInvalido }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Identificação") {
                    TextField("Nº do cliente", value: $numero, format: .number.grouping(.never))
                    if numeroEmUso {
                        Text("O nº \(String(numero)) já é de outro cliente.")
                            .font(.callout)
                            .foregroundStyle(Color.destaque)
                    } else if cliente == nil {
                        Text("Sugerido: \(String(sugestao)), a ordem de chegada. Troque para cadastrar quem já é cliente.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    TextField("Nome", text: $nome, prompt: Text(tipo == .casal ? "Ex.: Ana e Pedro Lima" : "Nome completo"))
                    Picker("Tipo", selection: $tipo) {
                        ForEach(TipoCliente.allCases) { Text($0.titulo).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                if tipo == .casal {
                    ForEach(pessoas.indices, id: \.self) { i in
                        Section("Pessoa \(i + 1)") {
                            TextField("Nome", text: $pessoas[i].nome)
                            Picker("Gênero", selection: $pessoas[i].genero) {
                                ForEach(Genero.allCases) { Text($0.titulo).tag($0) }
                            }
                            Toggle("Informar aniversário", isOn: $pessoas[i].temAniversario)
                            if pessoas[i].temAniversario {
                                DatePicker("Aniversário", selection: $pessoas[i].aniversario, displayedComponents: .date)
                            }
                            TextField("Telefone (opcional)", text: $pessoas[i].telefone)
                            TextField("E-mail (opcional)", text: $pessoas[i].email)
                        }
                    }
                } else {
                    Section("Pessoa") {
                        Picker("Gênero", selection: $genero) {
                            ForEach(Genero.allCases) { Text($0.titulo).tag($0) }
                        }
                        Toggle("Informar aniversário", isOn: $temAniversario)
                        if temAniversario {
                            DatePicker("Aniversário", selection: $aniversario, displayedComponents: .date)
                        }
                    }
                }

                Section("Contato") {
                    TextField("Telefone", text: $telefone, prompt: Text("(31) 99999-9999"))
                    TextField("E-mail", text: $email)
                    TextField("Endereço", text: $endereco)
                    TextField("Cidade", text: $cidade)
                    Picker("UF", selection: $uf) {
                        Text("—").tag("")
                        ForEach(UF.todas, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section {
                    TextField("Link do Google Sheets", text: $planilhaURL, prompt: Text("https://docs.google.com/spreadsheets/…"))
                    if linkInvalido {
                        Text("Esse link não parece válido.").font(.callout).foregroundStyle(Color.destaque)
                    }
                    TextField("Nome da planilha (opcional)", text: $planilhaNome)
                } header: {
                    Text("Planilha")
                } footer: {
                    Text("Obrigatória para registrar encontros. Também dá para anexar um arquivo no arquivo do cliente.")
                        .foregroundStyle(.secondary)
                }

                Section("Observações") {
                    TextEditor(text: $observacoes)
                        .frame(minHeight: 70)
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                if let cliente {
                    Text("ID \(cliente.id.uuidString)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.tertiary)
                        .textSelection(.enabled)
                }
                Spacer()
                Button("Cancelar") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(cliente == nil ? "Cadastrar" : "Salvar", action: salvar)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!valido)
            }
            .padding(16)
        }
        .frame(minWidth: 560, idealWidth: 620, minHeight: 620, idealHeight: 760)
        .onAppear(perform: carregar)
    }

    private func carregar() {
        guard !carregado else { return }
        carregado = true
        guard let c = cliente else {
            numero = sugestao
            return
        }
        numero = c.numero
        nome = c.nome
        tipo = c.tipo
        genero = c.genero
        temAniversario = c.aniversario != nil
        aniversario = c.aniversario ?? .now
        telefone = c.telefone
        email = c.email
        endereco = c.endereco
        cidade = c.cidade
        uf = c.uf
        observacoes = c.observacoes
        planilhaURL = c.planilhaURL
        planilhaNome = c.planilhaNome
        var lista = c.pessoasOrdenadas.map {
            PessoaRascunho(existente: $0, nome: $0.nome, genero: $0.genero, temAniversario: $0.aniversario != nil,
                           aniversario: $0.aniversario ?? .now, telefone: $0.telefone, email: $0.email)
        }
        while lista.count < 2 { lista.append(PessoaRascunho()) }
        pessoas = lista
    }

    private func salvar() {
        let c: Cliente
        if let cliente {
            c = cliente
        } else {
            c = Cliente()
            ctx.insert(c)
        }
        c.numero = numero
        c.nome = nome.aparado
        c.tipo = tipo
        c.genero = tipo == .casal ? .naoInformado : genero
        c.aniversario = (tipo != .casal && temAniversario) ? aniversario : nil
        c.telefone = telefone.aparado
        c.email = email.aparado
        c.endereco = endereco.aparado
        c.cidade = cidade.aparado
        c.uf = uf
        c.observacoes = observacoes
        c.planilhaURL = Links.normalizar(planilhaURL)
        c.planilhaNome = planilhaNome.aparado

        let existentes = c.pessoas ?? []
        var manter: Set<UUID> = []
        if tipo == .casal {
            for (i, r) in pessoas.enumerated() where !r.nome.aparado.isEmpty || r.temAniversario {
                let p: Pessoa
                if let e = r.existente {
                    p = e
                } else {
                    p = Pessoa()
                    ctx.insert(p)
                    p.cliente = c
                }
                p.nome = r.nome.aparado
                p.genero = r.genero
                p.aniversario = r.temAniversario ? r.aniversario : nil
                p.telefone = r.telefone.aparado
                p.email = r.email.aparado
                p.ordem = i
                manter.insert(p.id)
            }
        }
        for p in existentes where !manter.contains(p.id) {
            ctx.delete(p)
        }

        Numeracao.registrar(numero)
        try? ctx.save()
        if cliente == nil { aoCriar?(c) }
        dismiss()
    }
}
