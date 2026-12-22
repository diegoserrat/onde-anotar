import SwiftData
import SwiftUI

/// Registers a new client or edits an existing one.
struct ClientFormView: View {
    let client: Client?
    /// Stage of a new record. Ignored when editing.
    let stage: ClientStage
    /// Responsible client chosen beforehand (a new prospect created from a client's file).
    let presetResponsible: Client?
    var onCreate: ((Client) -> Void)?

    @Environment(\.modelContext) private var context
    @Query(sort: \Client.number) private var allClients: [Client]
    @AppStorage(ClientNumbering.storageKey) private var highestIssued = 0
    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays

    @State private var draft = ClientDraft()
    @State private var isLoaded = false
    @State private var lookup = PostalCodeLookupState.idle
    /// CEP digits already looked up (or loaded), so the address is not overwritten again.
    @State private var lookedUpPostalCode = ""
    @State private var origins: [String] = []

    private let postalCodes = PostalCodeService()

    init(client: Client?, stage: ClientStage = .client, responsible: Client? = nil, onCreate: ((Client) -> Void)? = nil) {
        self.client = client
        self.stage = client?.stage ?? stage
        self.presetResponsible = responsible
        self.onCreate = onCreate
    }

    /// Clients who can be responsible for a prospect: registered, not archived (the
    /// current choice stays listed even if archived).
    private var responsibleCandidates: [Client] {
        allClients.filter { candidate in
            !candidate.isProspect && candidate.id != client?.id
                && (!candidate.isArchived || candidate.id == draft.responsibleClient?.id)
        }
    }

    private var isProspect: Bool { draft.stage == .prospect }

    private var title: String {
        if client == nil { return draft.stage.newTitle }
        return isProspect ? "Editar paquerinha" : "Editar cliente"
    }

    private var suggestedNumber: Int { ClientNumbering.next(in: context, highestIssued: highestIssued) }
    private var numberInUse: Bool { ClientNumbering.isInUse(draft.number, excluding: client?.id, in: context) }
    private var canSave: Bool {
        let numberIsValid = isProspect || (draft.number > 0 && !numberInUse)
        return !draft.name.trimmed.isEmpty && numberIsValid && draft.responsibleClientIsValid
            && draft.maskedFieldsAreValid && draft.spreadsheetLinkIsValid
    }

    private var defaultInterval: Int { isProspect ? prospectIntervalDays : clientIntervalDays }

    var body: some View {
        FormSheet(
            title,
            subtitle: client?.reference,
            primary: SheetAction(
                title: client == nil ? "Cadastrar" : "Salvar",
                isEnabled: canSave,
                help: canSave ? nil : isProspect
                    ? "Preencha o nome, escolha o cliente responsável e corrija os campos destacados"
                    : "Preencha o nome e corrija os campos destacados",
                perform: save
            ),
            width: 600
        ) {
            identificationSection
            personSections
            contactSection
            addressSection
            remindersSection
            spreadsheetSection
            Section("Observações") {
                TextEditor(text: $draft.notes)
                    .frame(minHeight: 70)
                    .accessibilityLabel("Observações")
            }
        } footerLeading: {
            if let client {
                Text("ID \(client.id.uuidString)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
            }
        }
        .frame(minHeight: 620, idealHeight: 780)
        .onAppear(perform: load)
        .task(id: draft.postalCode) { await lookUpPostalCode() }
    }

    // MARK: Sections

    private var identificationSection: some View {
        Section {
            if !isProspect { numberField }
            TextField("Nome", text: $draft.name,
                      prompt: Text(draft.kind == .couple ? "Ex.: Ana e Pedro Lima" : "Nome completo"))
                .accessibilityIdentifier("client.name")
            Picker("Tipo", selection: $draft.kind) {
                ForEach(ClientKind.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if isProspect {
                responsiblePicker
            } else {
                // A prospect's origin is always a referral by its responsible client.
                LabeledContent("De onde veio") {
                    SuggestionField(text: $draft.origin, suggestions: origins,
                                    placeholder: "Ex.: Indicação, Instagram", identifier: "client.origin")
                }
            }
        } header: {
            Text("Identificação")
        } footer: {
            Text(isProspect
                 ? "Paquerinha ainda não é cliente, por isso não recebe número. Ele vem quando ela fechar. Toda paquerinha fica com um cliente responsável e entra como indicação dele."
                 : "Em \u{201C}De onde veio\u{201D}, escolha da lista para não escrever a mesma origem de jeitos diferentes.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var responsiblePicker: some View {
        Picker("Cliente responsável", selection: $draft.responsibleClient) {
            Text("Escolha um cliente…").tag(Client?.none)
            ForEach(responsibleCandidates) { Text($0.reference).tag(Client?.some($0)) }
        }
        .accessibilityIdentifier("client.responsible")
        if draft.responsibleClient == nil {
            Text(responsibleCandidates.isEmpty
                 ? "Cadastre um cliente antes: toda paquerinha fica com um cliente responsável."
                 : "Escolha o cliente responsável por esta paquerinha.")
                .font(.callout)
                .foregroundStyle(Color.emphasis)
        }
    }

    @ViewBuilder
    private var numberField: some View {
        TextField("Nº do cliente", value: $draft.number, format: .number.grouping(.never))
            .accessibilityIdentifier("client.number")
        if numberInUse {
                Text("O nº \(String(draft.number)) já é de outro cliente.")
                    .font(.callout)
                    .foregroundStyle(Color.emphasis)
            } else if client == nil {
                Text("Sugerido: \(String(suggestedNumber)), a ordem de chegada. Troque para cadastrar quem já é cliente.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
        }
    }

    private var remindersSection: some View {
        Section {
            Toggle("Lembrar de falar com \(isProspect ? "esta paquerinha" : "este cliente")", isOn: $draft.remindersEnabled)
            if draft.remindersEnabled {
                Picker("Falar a cada", selection: $draft.contactIntervalDays) {
                    Text("Padrão (\(ReminderInterval.title(defaultInterval)))").tag(0)
                    Divider()
                    ForEach(ReminderInterval.options, id: \.self) { Text(ReminderInterval.title($0)).tag($0) }
                }
            }
        } header: {
            Text("Lembretes")
        } footer: {
            Text(isProspect
                 ? "Passado o prazo desde o último contato, ela aparece no aviso da tela Paquerinhas."
                 : "Passado o prazo desde o último contato, o cliente aparece no filtro \u{201C}Hora de falar\u{201D}. O padrão muda em Ajustes.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var personSections: some View {
        if draft.kind == .couple {
            ForEach($draft.people) { $person in
                Section("Pessoa \((draft.people.firstIndex { $0.id == person.id } ?? 0) + 1)") {
                    TextField("Nome", text: $person.name)
                    genderPicker($person.gender)
                    MaskedTextField("Aniversário", text: $person.birthday, mask: .birthday)
                    MaskedTextField("Telefone (opcional)", text: $person.phone, mask: .phone)
                    MaskedTextField("E-mail (opcional)", text: $person.email, mask: .email)
                }
            }
        } else {
            Section("Pessoa") {
                genderPicker($draft.gender)
                MaskedTextField("Aniversário", text: $draft.birthday, mask: .birthday)
            }
        }
    }

    private var contactSection: some View {
        Section("Contato") {
            MaskedTextField("Telefone", text: $draft.phone, mask: .phone)
            MaskedTextField("E-mail", text: $draft.email, mask: .email)
        }
    }

    private var addressSection: some View {
        Section {
            MaskedTextField("CEP", text: $draft.postalCode, mask: .postalCode)
            lookupStatus
            TextField("Endereço", text: $draft.street, prompt: Text("Rua, avenida…"))
            TextField("Número", text: $draft.streetNumber)
            TextField("Complemento", text: $draft.complement, prompt: Text("Apto, bloco…"))
            TextField("Bairro", text: $draft.neighborhood)
            TextField("Cidade", text: $draft.city)
            Picker("UF", selection: $draft.stateCode) {
                Text("—").tag("")
                ForEach(BrazilianState.all, id: \.self) { Text($0).tag($0) }
            }
        } header: {
            Text("Endereço")
        } footer: {
            Text("Digite o CEP para preencher o endereço sozinho.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var lookupStatus: some View {
        switch lookup {
        case .idle:
            EmptyView()
        case .searching:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Buscando endereço…").foregroundStyle(.secondary)
            }
            .font(.callout)
        case .found:
            Label("Endereço preenchido pelo CEP. Falta o número.", systemImage: "checkmark.circle.fill")
                .font(.callout)
                .foregroundStyle(.green)
        case .failed(let message):
            Text(message)
                .font(.callout)
                .foregroundStyle(Color.emphasis)
        }
    }

    private var spreadsheetSection: some View {
        Section {
            OptionalLinkField("Link da planilha", addTitle: "Adicionar link da planilha", text: $draft.spreadsheetURL)
            if !draft.spreadsheetURL.isEmpty {
                TextField("Nome da planilha", text: $draft.spreadsheetName, prompt: Text("Opcional"))
            }
        } header: {
            Text("Planilha")
        } footer: {
            Text("Opcional. Aceita link do Google Sheets ou de qualquer outro lugar. Também dá para anexar o arquivo no arquivo do cliente.")
                .foregroundStyle(.secondary)
        }
    }

    private func genderPicker(_ selection: Binding<Gender>) -> some View {
        Picker("Gênero", selection: selection) {
            ForEach(Gender.allCases) { Text($0.title).tag($0) }
        }
    }

    // MARK: Actions

    private func load() {
        guard !isLoaded else { return }
        isLoaded = true
        origins = ClientOrigins.all(in: context)
        if let client {
            draft = ClientDraft(client: client)
            lookedUpPostalCode = client.postalCode.filter(\.isNumber)
        } else {
            draft.stage = stage
            draft.number = stage == .prospect ? 0 : suggestedNumber
            draft.responsibleClient = presetResponsible
        }
    }

    private func lookUpPostalCode() async {
        let digits = draft.postalCode.filter(\.isNumber)
        guard digits.count == 8 else {
            lookup = .idle
            return
        }
        guard digits != lookedUpPostalCode else { return }
        lookup = .searching
        do {
            let address = try await postalCodes.lookup(digits)
            guard !Task.isCancelled else { return }
            draft.fill(from: address)
            lookedUpPostalCode = digits
            lookup = .found
        } catch {
            guard !Task.isCancelled else { return }
            lookup = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }

    private func save() {
        let target: Client
        if let client {
            target = client
        } else {
            target = Client()
            context.insert(target)
        }
        draft.apply(to: target, in: context, origins: origins)
        if !isProspect { ClientNumbering.register(draft.number) }
        try? context.save()
        if client == nil { onCreate?(target) }
    }
}

private enum PostalCodeLookupState: Equatable {
    case idle, searching, found
    case failed(String)
}
