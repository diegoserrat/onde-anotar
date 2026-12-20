import SwiftData
import SwiftUI

/// Registro de um encontro. Só salva como encontro feito com anotações e planilha;
/// sem elas, dá para guardar como rascunho.
struct EncontroFormView: View {
    let cliente: Cliente
    let encontro: Encontro?

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss

    @State private var numero = 1
    @State private var data = Date.now
    @State private var anotacoes = ""
    @State private var planilha = ""
    @State private var vincularAoCliente = true
    @State private var carregado = false

    private var anotacoesOk: Bool { !anotacoes.aparado.isEmpty }
    private var planilhaOk: Bool { !planilha.aparado.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    LabeledContent("Cliente", value: "Nº \(cliente.numero) · \(cliente.nome)")
                    TextField("Nº do encontro", value: $numero, format: .number.grouping(.never))
                    DatePicker("Data", selection: $data)
                }
                Section("Anotações") {
                    TextEditor(text: $anotacoes)
                        .font(.body)
                        .frame(minHeight: 240)
                }
                Section {
                    TextField("Planilha usada", text: $planilha, prompt: Text("Link do Google Sheets"))
                    if !cliente.temPlanilha && planilhaOk {
                        Toggle("Vincular também como planilha do cliente", isOn: $vincularAoCliente)
                    }
                } header: {
                    Text("Planilha")
                } footer: {
                    if cliente.temPlanilha {
                        Text("Preenchida com a planilha do cliente. Troque se usou outra.").foregroundStyle(.secondary)
                    } else {
                        Text("Este cliente ainda não tem planilha. Cole o link para continuar.").foregroundStyle(Color.destaque)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack(spacing: 12) {
                Requisito(ok: anotacoesOk, texto: "Anotações")
                Requisito(ok: planilhaOk, texto: "Planilha")
                Spacer()
                Button("Cancelar") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Salvar rascunho") { salvar(rascunho: true) }
                    .disabled(!anotacoesOk && !planilhaOk)
                Button("Salvar encontro") { salvar(rascunho: false) }
                    .keyboardShortcut("s", modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(!(anotacoesOk && planilhaOk))
                    .help(anotacoesOk && planilhaOk ? "Salvar (⌘S)" : "Preencha as anotações e a planilha")
            }
            .padding(16)
        }
        .frame(minWidth: 600, idealWidth: 680, minHeight: 600, idealHeight: 700)
        .onAppear(perform: carregar)
    }

    private func carregar() {
        guard !carregado else { return }
        carregado = true
        if let e = encontro {
            numero = e.numero
            data = e.data
            anotacoes = e.anotacoes
            planilha = e.planilhaURL
        } else {
            numero = cliente.proximoNumeroEncontro
            planilha = cliente.referenciaPlanilha
        }
    }

    private func salvar(rascunho: Bool) {
        let e: Encontro
        if let encontro {
            e = encontro
        } else {
            e = Encontro()
            ctx.insert(e)
            e.cliente = cliente
        }
        e.numero = max(1, numero)
        e.data = data
        e.anotacoes = anotacoes
        e.planilhaURL = planilha.aparado
        e.rascunho = rascunho
        if !cliente.temPlanilha, vincularAoCliente, Links.url(planilha) != nil {
            cliente.planilhaURL = Links.normalizar(planilha)
        }
        try? ctx.save()
        dismiss()
    }
}
