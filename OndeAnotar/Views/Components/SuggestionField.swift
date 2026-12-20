import AppKit
import SwiftUI

/// A text field with a list of values already used that completes as you type and opens
/// as a menu (the Mac's combo box). Any new text is accepted too.
///
/// ```swift
/// LabeledContent("De onde veio") {
///     SuggestionField(text: $draft.origin, suggestions: origins, placeholder: "Ex.: Instagram")
/// }
/// ```
struct SuggestionField: NSViewRepresentable {
    @Binding var text: String
    var suggestions: [String]
    var placeholder = ""
    var identifier: String?

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSComboBox {
        let box = NSComboBox()
        box.completes = true
        box.usesDataSource = false
        box.hasVerticalScroller = true
        box.numberOfVisibleItems = 10
        box.placeholderString = placeholder
        box.delegate = context.coordinator
        box.setContentHuggingPriority(.defaultLow, for: .horizontal)
        if let identifier { box.setAccessibilityIdentifier(identifier) }
        return box
    }

    func updateNSView(_ box: NSComboBox, context: Context) {
        context.coordinator.text = $text
        if (box.objectValues as? [String]) != suggestions {
            box.removeAllItems()
            box.addItems(withObjectValues: suggestions)
        }
        if box.stringValue != text { box.stringValue = text }
    }

    @MainActor
    final class Coordinator: NSObject, NSComboBoxDelegate {
        var text: Binding<String>

        init(text: Binding<String>) { self.text = text }

        func controlTextDidChange(_ notification: Notification) {
            guard let box = notification.object as? NSComboBox else { return }
            text.wrappedValue = box.stringValue
        }

        func comboBoxSelectionDidChange(_ notification: Notification) {
            guard let box = notification.object as? NSComboBox,
                  let value = box.objectValueOfSelectedItem as? String else { return }
            text.wrappedValue = value
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            guard let box = notification.object as? NSComboBox else { return }
            text.wrappedValue = box.stringValue
        }
    }
}

private struct SuggestionFieldPreview: View {
    @State private var origin = ""

    var body: some View {
        Form {
            LabeledContent("De onde veio") {
                SuggestionField(text: $origin, suggestions: ["Indicação", "Instagram", "Site"], placeholder: "Ex.: Instagram")
            }
        }
        .padding()
    }
}

#Preview { SuggestionFieldPreview() }
