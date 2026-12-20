import SwiftUI

/// An optional link: starts as an "add link" button and only becomes a text field
/// when the user chooses to add one. Any web address is accepted.
struct OptionalLinkField: View {
    private let title: String
    private let addTitle: String
    @Binding private var text: String

    @State private var isAdding = false
    @FocusState private var isFocused: Bool

    init(_ title: String, addTitle: String, text: Binding<String>) {
        self.title = title
        self.addTitle = addTitle
        self._text = text
    }

    private var isInvalid: Bool {
        !text.trimmed.isEmpty && SpreadsheetLink.url(text) == nil
    }

    var body: some View {
        if isAdding || !text.isEmpty {
            LabeledContent(title) {
                HStack(spacing: 6) {
                    TextField(title, text: $text, prompt: Text("Cole o link"))
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                        .focused($isFocused)
                    Button("Remover link", systemImage: "xmark.circle.fill") {
                        text = ""
                        isAdding = false
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                }
            }
            .onAppear { if text.isEmpty { isFocused = true } }
            if isInvalid {
                Text("Esse link não parece válido. Copie o endereço da barra do navegador.")
                    .font(.callout)
                    .foregroundStyle(Color.emphasis)
            }
        } else {
            Button {
                isAdding = true
            } label: {
                Label(addTitle, systemImage: "link.badge.plus")
            }
            .buttonStyle(.borderless)
        }
    }
}

#Preview {
    @Previewable @State var link = ""
    Form {
        OptionalLinkField("Link da planilha", addTitle: "Adicionar link da planilha", text: $link)
    }
    .formStyle(.grouped)
}
