import SwiftUI

/// A button in a `FormSheet` footer.
struct SheetAction {
    let title: String
    var isEnabled: Bool = true
    /// Tooltip, usually explaining why the action is disabled.
    var help: String?
    let perform: () -> Void
}

/// The app's reusable modal for creating and editing records.
///
/// Layout, top to bottom:
/// - a header with the title and an optional subtitle (usually the client);
/// - a grouped `Form` with the caller's fields, on the brand background;
/// - a footer with optional leading content, secondary actions, Cancel (Esc)
///   and the primary action (Return).
///
/// The sheet dismisses itself after any action runs, so callers only save data.
/// Use it inside `.sheet` or through `ClientSheet`.
struct FormSheet<Content: View, FooterLeading: View>: View {
    private let title: String
    private let subtitle: String?
    private let primary: SheetAction
    private let secondary: [SheetAction]
    private let width: CGFloat
    private let content: Content
    private let footerLeading: FooterLeading

    @Environment(\.dismiss) private var dismiss

    init(
        _ title: String,
        subtitle: String? = nil,
        primary: SheetAction,
        secondary: [SheetAction] = [],
        width: CGFloat = 500,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footerLeading: () -> FooterLeading
    ) {
        self.title = title
        self.subtitle = subtitle
        self.primary = primary
        self.secondary = secondary
        self.width = width
        self.content = content()
        self.footerLeading = footerLeading()
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Form { content }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
            Divider()
            footer
        }
        .frame(minWidth: width, idealWidth: width, minHeight: 260)
        .background(Color.appBackground)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title3.bold())
            if let subtitle {
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            footerLeading
            Spacer(minLength: 12)
            Button("Cancelar", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("sheet.cancel")
            ForEach(secondary.indices, id: \.self) { index in
                actionButton(secondary[index])
            }
            actionButton(primary)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("sheet.primary")
                .buttonStyle(.borderedProminent)
        }
        .padding(16)
    }

    private func actionButton(_ action: SheetAction) -> some View {
        Button(action.title) {
            action.perform()
            dismiss()
        }
        .disabled(!action.isEnabled)
        .help(action.help ?? "")
    }
}

extension FormSheet where FooterLeading == EmptyView {
    init(
        _ title: String,
        subtitle: String? = nil,
        primary: SheetAction,
        secondary: [SheetAction] = [],
        width: CGFloat = 500,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title, subtitle: subtitle, primary: primary, secondary: secondary, width: width,
                  content: content, footerLeading: { EmptyView() })
    }
}

#Preview {
    FormSheet("Novo contato", subtitle: "Nº 30 · Ana e Pedro Lima", primary: SheetAction(title: "Salvar") {}) {
        TextField("Resumo", text: .constant(""), prompt: Text("Ex.: confirmou o próximo encontro"))
    }
}
