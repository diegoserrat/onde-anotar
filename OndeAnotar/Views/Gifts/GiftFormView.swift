import SwiftData
import SwiftUI

/// Records a gift sent to a client.
struct GiftFormView: View {
    let client: Client
    let gift: Gift?
    var initialOccasion = ""

    @Environment(\.modelContext) private var context

    @State private var date = Date.now
    @State private var title = ""
    @State private var occasion = ""
    @State private var value: Double?
    @State private var isLoaded = false

    private static let suggestedOccasions = ["Aniversário", "Boas-vindas", "Fim do plano", "Fim de ano", "Indicação"]

    var body: some View {
        FormSheet(
            gift == nil ? "Novo presente" : "Editar presente",
            subtitle: client.reference,
            primary: SheetAction(
                title: "Salvar",
                isEnabled: !title.trimmed.isEmpty,
                help: title.trimmed.isEmpty ? "Diga qual foi o presente" : nil,
                perform: save
            )
        ) {
            Section {
                DatePicker("Enviado em", selection: $date, displayedComponents: .date)
                TextField("Presente", text: $title, prompt: Text("Ex.: livro, flores, kit café"))
                LabeledContent("Ocasião") {
                    HStack(spacing: 6) {
                        TextField("Ocasião", text: $occasion, prompt: Text("Ex.: Aniversário"))
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                        Menu("Sugestões") {
                            ForEach(Self.suggestedOccasions, id: \.self) { suggestion in
                                Button(suggestion) { occasion = suggestion }
                            }
                        }
                        .fixedSize()
                    }
                }
                TextField("Valor (opcional)", value: $value, format: .currency(code: "BRL"), prompt: Text("R$ 0,00"))
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !isLoaded else { return }
        isLoaded = true
        if let gift {
            date = gift.date
            title = gift.title
            occasion = gift.occasion
            value = gift.value
        } else {
            occasion = initialOccasion
        }
    }

    private func save() {
        let target: Gift
        if let gift {
            target = gift
        } else {
            target = Gift()
            context.insert(target)
            target.client = client
        }
        target.date = date
        target.title = title.trimmed
        target.occasion = occasion.trimmed
        target.value = value
        try? context.save()
    }
}
