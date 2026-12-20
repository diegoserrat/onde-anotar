import SwiftData
import SwiftUI

struct ContatoFormView: View {
    let cliente: Cliente
    let contato: Contato?

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss

    @State private var data = Date.now
    @State private var meio: MeioContato = .whatsapp
    @State private var resumo = ""
    @State private var carregado = false

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    LabeledContent("Cliente", value: "Nº \(cliente.numero) · \(cliente.nome)")
                    DatePicker("Data", selection: $data)
                    Picker("Meio", selection: $meio) {
                        ForEach(MeioContato.registraveis) { m in
                            Label(m.titulo, systemImage: m.simbolo).tag(m)
                        }
                    }
                    TextField("Resumo", text: $resumo, prompt: Text("Ex.: confirmou o próximo encontro"), axis: .vertical)
                        .lineLimit(2...5)
                } footer: {
                    Text("Os encontros entram sozinhos no histórico de contatos.").foregroundStyle(.secondary)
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
            }
            .padding(16)
        }
        .frame(minWidth: 460, idealWidth: 500, minHeight: 320)
        .onAppear {
            guard !carregado else { return }
            carregado = true
            if let contato {
                data = contato.data
                meio = contato.meio
                resumo = contato.resumo
            }
        }
    }

    private func salvar() {
        let c: Contato
        if let contato {
            c = contato
        } else {
            c = Contato()
            ctx.insert(c)
            c.cliente = cliente
        }
        c.data = data
        c.meio = meio
        c.resumo = resumo.aparado
        try? ctx.save()
        dismiss()
    }
}
