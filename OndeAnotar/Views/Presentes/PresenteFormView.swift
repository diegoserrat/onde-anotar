import SwiftData
import SwiftUI

struct PresenteFormView: View {
    let cliente: Cliente
    let presente: Presente?
    var ocasiaoInicial = ""

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss

    @State private var data = Date.now
    @State private var descricao = ""
    @State private var ocasiao = ""
    @State private var valor: Double?
    @State private var carregado = false

    private let ocasioes = ["Aniversário", "Boas-vindas", "Fim do plano", "Fim de ano", "Indicação"]

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    LabeledContent("Cliente", value: "Nº \(cliente.numero) · \(cliente.nome)")
                    DatePicker("Enviado em", selection: $data, displayedComponents: .date)
                    TextField("Presente", text: $descricao, prompt: Text("Ex.: livro, flores, kit café"))
                    HStack {
                        TextField("Ocasião", text: $ocasiao)
                        Menu("Sugestões") {
                            ForEach(ocasioes, id: \.self) { o in
                                Button(o) { ocasiao = o }
                            }
                        }
                        .fixedSize()
                    }
                    TextField("Valor (opcional)", value: $valor, format: .currency(code: "BRL"))
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                Spacer()
                Button("Cancelar") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Salvar", action: salvar)
                    .keyboardShortcut(.defaultAction)
                    .disabled(descricao.aparado.isEmpty)
            }
            .padding(16)
        }
        .frame(minWidth: 460, idealWidth: 500, minHeight: 340)
        .onAppear {
            guard !carregado else { return }
            carregado = true
            if let presente {
                data = presente.data
                descricao = presente.descricao
                ocasiao = presente.ocasiao
                valor = presente.valor
            } else {
                ocasiao = ocasiaoInicial
            }
        }
    }

    private func salvar() {
        let p: Presente
        if let presente {
            p = presente
        } else {
            p = Presente()
            ctx.insert(p)
            p.cliente = cliente
        }
        p.data = data
        p.descricao = descricao.aparado
        p.ocasiao = ocasiao.aparado
        p.valor = valor
        try? ctx.save()
        dismiss()
    }
}
