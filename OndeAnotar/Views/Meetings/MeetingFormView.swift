import SwiftData
import SwiftUI

/// Records a meeting. Notes are what make it a meeting; without them it can be
/// kept as a draft. The spreadsheet link is optional.
struct MeetingFormView: View {
    let client: Client
    let meeting: Meeting?

    @Environment(\.modelContext) private var context

    @State private var number = 1
    @State private var date = Date.now
    @State private var notes = ""
    @State private var spreadsheetURL = ""
    @State private var followUp: FollowUpChoice = .usual
    @State private var followUpDate = Date.now
    @State private var isLoaded = false

    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays

    private var usualInterval: Int {
        client.contactInterval(ReminderSettings(clientIntervalDays: clientIntervalDays,
                                                prospectIntervalDays: prospectIntervalDays))
    }

    private var hasNotes: Bool { !notes.trimmed.isEmpty }
    private var linkIsValid: Bool { spreadsheetURL.trimmed.isEmpty || SpreadsheetLink.url(spreadsheetURL) != nil }

    var body: some View {
        FormSheet(
            meeting == nil ? "Novo encontro" : "Encontro \(number)",
            subtitle: client.reference,
            primary: SheetAction(
                title: "Salvar encontro",
                isEnabled: hasNotes && linkIsValid,
                help: hasNotes ? nil : "Escreva as anotações do encontro",
                perform: { save(isDraft: false) }
            ),
            secondary: [
                SheetAction(
                    title: "Salvar rascunho",
                    isEnabled: (hasNotes || !spreadsheetURL.trimmed.isEmpty) && linkIsValid,
                    perform: { save(isDraft: true) }
                ),
            ],
            width: 680
        ) {
            Section {
                TextField("Nº do encontro", value: $number, format: .number.grouping(.never))
                DatePicker("Data", selection: $date)
            }
            Section("Anotações") {
                TextEditor(text: $notes)
                    .font(.body)
                    .frame(minHeight: 240)
                    .accessibilityLabel("Anotações")
            }
            if client.remindersEnabled {
                Section {
                    Picker("Retomar contato", selection: $followUp) {
                        Text("No prazo de sempre (\(ReminderInterval.title(usualInterval)))").tag(FollowUpChoice.usual)
                        Divider()
                        ForEach(FollowUpChoice.presets, id: \.self) { Text($0.title).tag($0) }
                        Divider()
                        Text("Escolher a data…").tag(FollowUpChoice.custom)
                    }
                    if followUp == .custom {
                        DatePicker("Data combinada", selection: $followUpDate, in: date..., displayedComponents: .date)
                    }
                } header: {
                    Text("Próximo contato")
                } footer: {
                    Text("Nesse dia \(client.name) entra em \u{201C}Hora de falar\u{201D}. Se vocês se falarem antes, volta a valer o prazo de sempre.")
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                OptionalLinkField("Planilha usada", addTitle: "Adicionar link da planilha usada", text: $spreadsheetURL)
            } header: {
                Text("Planilha")
            } footer: {
                Text("Opcional. Pode ser de qualquer lugar: Google Sheets, OneDrive, Dropbox…")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 600, idealHeight: 700)
        .onAppear(perform: load)
    }

    private func load() {
        guard !isLoaded else { return }
        isLoaded = true
        if let meeting {
            number = meeting.number
            date = meeting.date
            notes = meeting.notes
            spreadsheetURL = meeting.spreadsheetURL
            if let agreed = meeting.nextContactDate {
                followUp = .custom
                followUpDate = agreed
            }
        } else {
            number = client.nextMeetingNumber
        }
    }

    private func save(isDraft: Bool) {
        let target: Meeting
        if let meeting {
            target = meeting
        } else {
            target = Meeting()
            context.insert(target)
            target.client = client
        }
        target.number = max(1, number)
        target.date = date
        target.notes = notes
        target.spreadsheetURL = SpreadsheetLink.normalized(spreadsheetURL)
        target.isDraft = isDraft
        target.nextContactDate = followUp.date(after: date, custom: followUpDate)
        try? context.save()
    }
}

/// When to talk again after a meeting.
enum FollowUpChoice: Hashable {
    case usual
    case days(Int)
    case custom

    static let presets: [FollowUpChoice] = [.days(7), .days(15), .days(30), .days(90)]

    var title: String {
        switch self {
        case .usual: "No prazo de sempre"
        case .days(let n): "Daqui a \(ReminderInterval.title(n))"
        case .custom: "Escolher a data…"
        }
    }

    /// The agreed date, or `nil` to follow the client's usual interval.
    func date(after meetingDate: Date, custom: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .usual: nil
        case .days(let n): calendar.date(byAdding: .day, value: n, to: meetingDate)
        case .custom: custom
        }
    }
}
