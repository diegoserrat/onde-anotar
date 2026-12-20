import SwiftUI

/// A form text field that formats while typing (phone, CEP, date, e-mail) and,
/// after the field loses focus, explains when the value is incomplete.
struct MaskedTextField: View {
    private let title: String
    @Binding private var text: String
    private let mask: InputMask
    private let prompt: String?

    @FocusState private var isFocused: Bool

    init(_ title: String, text: Binding<String>, mask: InputMask, prompt: String? = nil) {
        self.title = title
        self._text = text
        self.mask = mask
        self.prompt = prompt
    }

    private var showsError: Bool {
        !isFocused && !text.isEmpty && !mask.isComplete(text)
    }

    var body: some View {
        TextField(title, text: $text, prompt: Text(prompt ?? mask.placeholder))
            .focused($isFocused)
            .accessibilityIdentifier("field.\(title)")
            .onChange(of: text) { _, newValue in
                let formatted = mask.apply(newValue)
                if formatted != newValue { text = formatted }
            }
        if showsError {
            Text(mask.invalidMessage)
                .font(.callout)
                .foregroundStyle(Color.emphasis)
        }
    }
}

#Preview {
    @Previewable @State var phone = "31999991234"
    @Previewable @State var date = "1910198"
    Form {
        MaskedTextField("Telefone", text: $phone, mask: .phone)
        MaskedTextField("Aniversário", text: $date, mask: .birthday)
    }
    .formStyle(.grouped)
}
